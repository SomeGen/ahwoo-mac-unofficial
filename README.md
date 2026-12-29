# Ahwoo on Apple silicon

An unofficial, source-only installer for macOS. You supply Ahwoo’s original Linux x64 archive. The installer builds a local Mac launcher. Torpedia runs through Wine. Kitten Space Agency (KSA) runs natively on Apple silicon thanks to [renancamm’s Kitten Space Agency Mac Port](https://github.com/renancamm/ksa-macos-port).

> **Other Ahwoo games are untested.**

During setup, the installer converts the downloaded desktop client’s own icon into a Mac icon locally. No Ahwoo artwork is stored in this repository. You get the desktop client from Ahwoo and download the game through your own account. No Windows computer or CrossOver installation is required.

## Choose your installation

| Wine build | How to install | Translator | App to reopen |
| --- | --- | --- | --- |
| ARM64 MetalSharp Wine (experimental) | Double-click **Install Ahwoo ARM64.command** | CrossArchitecture by default, switchable to FEX | `~/Applications/Ahwoo/Ahwoo.app` |
| Intel Wine | Double-click **Install Ahwoo.command** | Rosetta | `~/Applications/Ahwoo (Rosetta)/Ahwoo.app` |

**For CrossArchitecture**, use the ARM64 installer. **For Rosetta**, use the original installer. You can keep both installations on the same Mac. Each has its own game download and saves.

## Install

You need an Apple silicon Mac, an internet connection and an Ahwoo account with access to the game you want to play.

1. Download [Ahwoo’s Linux x64 launcher](https://install.ahwoo.com/linux-x64/tar/Ahwoo.tar.gz). Keep **Ahwoo.tar.gz** compressed. If Safari expands it, use the Terminal download below.
2. [Download the main branch](https://github.com/SomeGen/ahwoo-mac-unofficial/archive/refs/heads/main.zip) and extract the ZIP. Keep the folder together.
3. Install Apple’s Command Line Tools if needed. Run `xcode-select --install` in Terminal and wait for installation to finish.
4. Follow one of the two setup options below. Leave Terminal open until setup completes.
5. When Ahwoo opens, sign in through the browser. Select **Torpedia** or **Kitten Space Agency** and click **Install**. Both use the default Windows x64 download. Click **Play** when ready.

Keep each app in its installation folder because Wine records absolute paths. You can drag the app to the Dock.

### Intel Wine with Rosetta

Allow about 5 GB of free space. This build requires [Rosetta](https://support.apple.com/en-au/102527). Double-click **Install Ahwoo.command** and select **Ahwoo.tar.gz** when prompted. You can also run the following command in the extracted repository.

```sh
./Install\ Ahwoo.command "$HOME/Downloads/Ahwoo.tar.gz"
```

### ARM64 Wine with CrossArchitecture or FEX

On macOS 27 or newer, allow about 10 GB of free space during setup. Double-click **Install Ahwoo ARM64.command** and select **Ahwoo.tar.gz**. New ARM64 installations start with **CrossArchitecture**. The equivalent command in a native ARM64 Terminal is

```sh
./Install\ Ahwoo.command --arm64 "$HOME/Downloads/Ahwoo.tar.gz"
```

To start with FEX instead, replace `--arm64` with `--fex`. Setup verifies the [MetalSharp Wine 17.0](https://github.com/metalsharp/MetalSharp-Wine/releases/tag/v17.0) signature, checks the ARM64 executables and verifies that the selected translator loads the Windows x64 .NET runtime from `C:\Program Files\dotnet\x64`.

## Kitten Space Agency (experimental)

In Ahwoo, install **Kitten Space Agency** and click **Play**. Leave the download target at **Windows_x64**. You do not need a second Linux game download. Both installer options still set up Wine for Torpedia. The translator setting only affects Torpedia.

On first launch, [Play KSA](src/Play%20KSA.command) downloads [Mac Port v6121.1](https://github.com/renancamm/ksa-macos-port/releases/tag/v6121.1) and verifies the ZIP’s SHA-256. The port’s standalone instructions use the Linux release. This launcher [prepares the .NET assemblies](src/PrepareKsa.cs) and copies the game content from Ahwoo’s Windows download. The port builds a separate Mac app from those files. Ahwoo keeps the original files for verification and updates. Later launches reuse the Mac app.

- **Compatibility** — The port requires Apple silicon and macOS 26 or later. Tested on an M4 Mac mini with macOS 27.0.1 and KSA **2026.12.16.6121**. The game reached a playable 3D scene. Online features are unverified.
- **Game updates** — This integration checks the KSA version before each launch. A different version needs a compatible port and an updated launcher script. The scheduled Ahwoo archive check only tracks the Ahwoo client.
- **Saves** — Open `~/Documents/My Games/Kitten Space Agency/saves/`. This folder is shared by KSA launches from either installation. The **Saves** shortcut in Ahwoo’s folder is for Torpedia.
- **Logs** — Check `.ahwoo-mac/tmp/ksa.log` in your installation folder for setup errors and `~/Documents/My Games/Kitten Space Agency/logs/console.log` for the game log.

### Mac port credits

Thanks to **[renancamm](https://github.com/renancamm) and the [KSA macOS Port Contributors](https://github.com/renancamm/ksa-macos-port)** for the native launcher, KSA Metal graphics driver and in-game **Mac Port** settings, including MetalFX upscaling and graphics presets. This repository connects their work to Ahwoo’s **Play** button.

The [port’s credits](https://github.com/renancamm/ksa-macos-port/blob/v6121.1/README.md#credits-and-license) recognise Agent P ([Luc8020](https://github.com/Luc8020)) for discovering how to run the game’s .NET code on Apple silicon and Denis ([denisk-dev](https://github.com/denisk-dev)) for leading the early Mac effort and testing. RocketWerkz develops [Kitten Space Agency](https://ahwoo.com/app/100000/kitten-space-agency/) and publishes the macOS libraries for its BRUTAL framework.

The port’s own code is available under the [MIT licence](https://github.com/renancamm/ksa-macos-port/blob/v6121.1/LICENSE). See its [third-party notices](https://github.com/renancamm/ksa-macos-port/blob/v6121.1/THIRD_PARTY_NOTICES.md) for the separate licences covering FMOD and other bundled components.

## Switch between CrossArchitecture and FEX

Existing ARM64 installations keep their current selection. If yours uses FEX, you can switch to CrossArchitecture without reinstalling.

1. Quit Torpedia. You can leave Ahwoo open.
2. In Finder, press **Command-Shift-G**, enter `~/Applications/Ahwoo/Ahwoo-Mac/` and press Return.
3. Double-click **Choose Translator.command**. Select **CrossArchitecture** or **FEX** and click **OK**.
4. Click **Play** in Ahwoo. The selection persists for future launches. Both translators use the same game, settings and saves.

To verify the active translator, double-click **Verify Ahwoo.command** in the same folder while the game is at the menu. Look for **Windows x64 translator loaded**. The tool also checks the macOS Rosetta flag for each listed process. The system-wide count includes unrelated apps.

### Switch to Rosetta or back to ARM64

Rosetta uses a separate Intel Wine installation. Quit Torpedia and Ahwoo, then open `~/Applications/Ahwoo (Rosetta)/Ahwoo.app`. If that app is missing, follow [Intel Wine with Rosetta](#intel-wine-with-rosetta) first. To return to ARM64, quit both apps and open `~/Applications/Ahwoo/Ahwoo.app`. The translator picker is available only in the ARM64 installation.

**Torpedia saves do not sync between installations.** Quit the game before copying a world. Copy its entire folder, including autosaves and checkpoints, between `~/Applications/Ahwoo/Saves/` and `~/Applications/Ahwoo (Rosetta)/Saves/`. Back up any same-named destination world before replacing it. If you installed an earlier version under `~/Applications/Torpedia/`, check its **Saves** folder as well.

### Observed performance

[MetalSharp’s translator option](https://github.com/metalsharp/MetalSharp-Wine/blob/v17.0/docs/OPTIONS.md) runs the Windows x64 code through Apple's CrossArchitecture framework inside ARM64 Wine. In one M4 Mac mini test on macOS 27.0.1, Torpedia 0.1.6091 reached the menu in 10.6 seconds with CrossArchitecture and 51 seconds with FEX. In the same saved world, the player reported 30–35 FPS at 3440 × 1295 and over 60 FPS in a smaller window with CrossArchitecture. FEX had fluctuated between 4 and 25 FPS. These observations are from one machine with Rosetta installed. Operation on a Mac without Rosetta remains unverified.

## Launcher archive

If you need to download the compressed archive in Terminal, use a fresh destination so you preserve any existing download.

```sh
curl -fL https://install.ahwoo.com/linux-x64/tar/Ahwoo.tar.gz -o "$HOME/Downloads/Ahwoo.tar.gz"
```

The installer checks your archive against [launchers.txt](launchers.txt). Each line records one accepted Linux x64 launcher version and its SHA-256. Older verified downloads remain usable. If your archive is newer than the list, download the [latest installer ZIP](https://github.com/SomeGen/ahwoo-mac-unofficial/archive/refs/heads/main.zip) after the automated check finishes. A local ZIP keeps the list it shipped with.

### Automatic launcher checks

[Check Ahwoo launcher](https://github.com/SomeGen/ahwoo-mac-unofficial/actions/workflows/ahwoo-launcher.yml) checks the [official version manifest](https://install.ahwoo.com/linux-x64/tar/version.json) every six hours. To check immediately, open that workflow and select **Run workflow** on **main**. A manual run also downloads and verifies the current archive even when the version is already listed.

For a new version, a read-only job downloads the official archive, compares its SHA-256 with the manifest and checks the two .NET bundle headers used by the installer. A separate job appends only the verified version and hash to `launchers.txt` on `main`. The workflow never runs or commits the downloaded programs. A changed hash for an existing version, a mismatched download or an unsupported bundle format fails the check and requires review.

This automates archive acceptance for new installations. The archive and manifest come from the same publisher, and these checks cannot establish full Mac compatibility. Setup fetches the desktop client separately. Existing installations do not update in the background.

## How it works

- The installer copies the supplied archive into a private temporary directory and checks its SHA-256 before extracting anything. Your archive stays unchanged.
- [dependencies.txt](dependencies.txt) pins downloads of .NET 10.0.16 for Mac and Windows, the Roslyn compiler, Mono.Cecil, native graphics libraries and the selected Wine build. The default is Wine Devel 11.23. Each download is checked before use.
- [Stage.cs](src/Stage.cs) extracts managed assemblies and targets the Mac .NET runtime. [Fetch.cs](src/Fetch.cs) compiles against the supplied launcher’s contracts and calls its update service once to obtain the current desktop release. That release is selected by Ahwoo and can change independently of the pinned downloads.
- [Adapt.cs](src/Adapt.cs) updates a local copy of the Avalonia rendering timer, sets the game directory and connects [GameBridge.cs](src/GameBridge.cs) to Ahwoo’s process launcher. Only the expected Torpedia executable goes through [Wine](src/Play%20Torpedia.command). Ahwoo still handles sign-in, access checks and downloads.
- [Host.m](src/Host.m) loads the ARM64 runtime and selects Ahwoo’s macOS Keychain option. The Mac app is locally signed and has no Apple notarisation. Only run source you trust.

## Saves and troubleshooting

In Finder, press **Command-Shift-G** and enter `~/Applications/Ahwoo` for ARM64 Wine or `~/Applications/Ahwoo (Rosetta)` for Intel Wine. **Saves** opens Torpedia’s local saved worlds. Back them up before reinstalling. The game launch log is in `.ahwoo-mac/tmp/torpedia.log` under the same folder.

- Setup refuses to overwrite an existing installation. Quit the game and launcher, back up the saves, then move the old folder aside before reinstalling.
- If Ahwoo cannot remember your login, continue for the session. There is no need to reset Keychain.
- Background updates of the desktop client are unavailable. Future Ahwoo releases may need changes to the installer.

## Tests

From the repository root, run `zsh tests/smoke.zsh` to check syntax, invalid input and overwrite protection without network access. Pass a valid archive as an argument to also verify its checksum and confirm it stays unchanged.

Run `python3 -m unittest discover -s tests` to test launcher updates offline. With Python 3.11 or newer and curl, `python3 tools/launcher.py --recheck` checks the live release without changing the version list.

```sh
zsh tests/smoke.zsh "$HOME/Downloads/Ahwoo.tar.gz"
./Install\ Ahwoo.command --verify-only "$HOME/Downloads/Ahwoo.tar.gz"
```

Pass `--arm64` before `--check` or `--verify-only` for CrossArchitecture, or `--fex` for FEX. Omit both for Rosetta. To reuse the downloaded ARM64 Wine ZIP, set `AHWOO_FEX_ARCHIVE` to its path. The installer verifies the same checksum either way.

For a **full installation** without opening the GUI, use `--check` in place of `--verify-only`. It downloads dependencies, builds the client, checks the configured paths and Play routing, creates the Wine profile and verifies Windows .NET. It leaves the installation in place. Account sign-in, game installation and gameplay require a separate manual check.

## Contributing

Keep original archives, extracted assemblies, game files, third-party source, generated apps, logs, credentials and saves out of commits and issue attachments. The Git ignore rules allow only the listed project files. Add new source paths explicitly when needed.

This independent project is unaffiliated with Ahwoo, Torpedia, RocketWerkz or the KSA Mac Port team. Obtain the launcher and games directly from their providers and follow their terms.
