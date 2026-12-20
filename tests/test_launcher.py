import hashlib
import io
import json
import os
from pathlib import Path
import struct
import tarfile
import tempfile
import unittest
from unittest.mock import patch

from tools import launcher


class LauncherTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.pins = self.root / "launchers.txt"
        self.old = "2026.12.9.1 " + "a" * 64 + "\n"
        self.pins.write_text(self.old)
        self.version = "2026.12.10.1"
        self.output = self.root / "outputs"
        env = patch.dict(os.environ, GITHUB_OUTPUT=str(self.output))
        env.start()
        self.addCleanup(env.stop)

    def archive(self, members=launcher.BUNDLES, major=6):
        # Synthetic bundle headers only. No vendor binaries or network required.
        data = struct.pack("<Q", 24) + launcher.MARKER + struct.pack("<III", major, 0, 1)
        buf = io.BytesIO()
        with tarfile.open(fileobj=buf, mode="w:gz") as tar:
            for name in members:
                member = tarfile.TarInfo(name)
                member.size = len(data)
                tar.addfile(member, io.BytesIO(data))
        return buf.getvalue()

    def run_check(self, payload, **overrides):
        info = dict(version=self.version, sha256=hashlib.sha256(payload).hexdigest(), file=launcher.ARCHIVE)
        info.update(overrides)

        def download(name, dest, limit):
            dest.write_bytes({"version.json": json.dumps(info).encode(), launcher.ARCHIVE: payload}[name])

        with patch.object(launcher, "download", download):
            launcher.check(self.pins)

    def test_new_version_survives_both_jobs_and_preserves_old_hash(self):
        payload = self.archive()
        self.run_check(payload)
        self.assertEqual(self.pins.read_text(), self.old)
        outputs = dict(line.split("=") for line in self.output.read_text().splitlines())
        digest = hashlib.sha256(payload).hexdigest()
        self.assertEqual(outputs, dict(version=self.version, digest=digest))
        launcher.record(self.pins, **outputs)
        launcher.record(self.pins, **outputs)
        self.assertEqual(self.pins.read_text(), self.old + f"{self.version} {digest}\n")

    def test_known_version_skips_archive(self):
        with patch.object(launcher, "download") as fetch:
            def manifest(name, dest, limit):
                dest.write_text(json.dumps(dict(version="2026.12.9.1", file=launcher.ARCHIVE, sha256="a"*64)))
            fetch.side_effect = manifest
            launcher.check(self.pins)
            fetch.assert_called_once()
        self.assertFalse(self.output.exists())

    def test_invalid_release_cannot_be_recorded(self):
        for version, digest in [("2026.12.9.1", "b"*64), ("2026.12.8.1", "b"*64),
                                (self.version, "a"*64), (self.version, "short"),
                                (self.version + "\nextra", "b"*64)]:
            with self.subTest(version=version), self.assertRaises(ValueError):
                launcher.record(self.pins, version, digest)
        self.assertEqual(self.pins.read_text(), self.old)

    def test_bad_downloads_never_produce_outputs(self):
        for archive, overrides in [(self.archive(), {"sha256": "b"*64}),
                                   (self.archive(), {"file": "../other.tar.gz"}),
                                   (self.archive(["ahwoo/ahwoo"]), {}),
                                   (self.archive(major=7), {})]:
            with self.assertRaises(ValueError):
                self.run_check(archive, **overrides)
        self.assertFalse(self.output.exists())
        self.assertEqual(self.pins.read_text(), self.old)
