"""Check Ahwoo's fixed Linux endpoint. Never execute or extract the downloaded program."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PINS = ROOT / "launchers.txt"
BASE = "https://install.ahwoo.com/linux-x64/tar/"
ARCHIVE = "Ahwoo.tar.gz"
BUNDLES = {"ahwoo/ahwoo", "ahwoo/Service/ahwoo_service"}
# Match the bundle format supported by src/Stage.cs.
MARKER = bytes.fromhex("8b1202b96a612038727b930214d7a032")


def version_key(version):
    if not isinstance(version, str) or not re.fullmatch(r"[0-9]{4}(?:\.[0-9]{1,10}){3}", version):
        raise ValueError("Unexpected launcher version")
    return tuple(map(int, version.split(".")))


def validate(version, digest):
    version_key(version)
    if not isinstance(digest, str) or not re.fullmatch(r"[0-9a-f]{64}", digest):
        raise ValueError("Invalid SHA-256")


def is_new(pins, version, digest):
    validate(version, digest)
    latest = ()
    for line in pins.read_text().splitlines():
        old, checksum = line.split()
        validate(old, checksum)
        latest = max(latest, version_key(old))
        if old == version:
            if digest != checksum:
                raise ValueError(f"Published hash changed for {version}. Review manually.")
            return False
        if digest == checksum:
            raise ValueError("Existing hash advertised under a different version")
    if not latest or version_key(version) <= latest:
        raise ValueError("Empty version list or unexpected older release")
    return True


def record(pins, version, digest):
    if is_new(pins, version, digest):
        with pins.open("a") as output:
            output.write(f"{version} {digest}\n")


def download(name, dest, limit):
    subprocess.run(["curl", "-q", "--fail", "--silent", "--show-error", "--retry", "2",
                    "--proto", "=https", "--max-time", "180", "--max-filesize", str(limit),
                    "--output", str(dest), BASE + name], check=True)
    if dest.stat().st_size > limit:
        raise ValueError("Unexpected download size")


def verify_archive(path, digest):
    with path.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
            raise ValueError("Archive does not match the published SHA-256")
    found = set()
    size = 0
    with tarfile.open(path, "r|gz") as archive:
        for member in archive:
            size += member.size
            if size > 512 * 1024**2 or member.size < 0:
                raise ValueError("Unexpected uncompressed size")
            if member.name not in BUNDLES:
                continue
            if member.name in found or not member.isfile() or member.size > 192 * 1024**2:
                raise ValueError("Invalid or duplicate launcher component")
            data = archive.extractfile(member).read()
            pos = data.find(MARKER)
            if pos < 8:
                raise ValueError("Missing .NET bundle header")
            offset = struct.unpack_from("<Q", data, pos - 8)[0]
            if offset + 12 > len(data) or struct.unpack_from("<I", data, offset)[0] != 6:
                raise ValueError("Unsupported .NET bundle format")
            found.add(member.name)
            del data
    if found != BUNDLES:
        raise ValueError("Missing launcher or service")


def check(pins, recheck=False):
    with tempfile.TemporaryDirectory() as folder:
        manifest = Path(folder) / "version.json"
        download(manifest.name, manifest, 16384)
        info = json.loads(manifest.read_bytes())
        if info["file"] != ARCHIVE:
            raise ValueError("Unexpected launcher filename")
        version, digest = info["version"], info["sha256"]
        new = is_new(pins, version, digest)
        if new or recheck:
            path = Path(folder) / ARCHIVE
            download(ARCHIVE, path, 256 * 1024**2)
            verify_archive(path, digest)
            print(f"Verified SHA-256 and both .NET bundle headers for {version}.")
    print(f"{version} is " + ("new." if new else "already accepted."))
    if new and "GITHUB_OUTPUT" in os.environ:
        with open(os.environ["GITHUB_OUTPUT"], "a") as output:
            output.write(f"version={version}\ndigest={digest}\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    options = parser.add_mutually_exclusive_group()
    options.add_argument("--recheck", action="store_true", help="Verify the download even for a known version")
    options.add_argument("--record", nargs=2, metavar=("VERSION", "SHA256"))
    args = parser.parse_args()
    if args.record:
        record(PINS, *args.record)
    else:
        check(PINS, args.recheck)
