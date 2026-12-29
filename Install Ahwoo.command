#!/bin/zsh -f
# Use an original Linux x64 tarball. Build everything in a private temporary directory.
set -eu
setopt pipefail extendedglob
umask 077
ulimit -c 0
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
project="${0:A:h}"
case "${1:-}" in
    --arm64) engine=crossarchitecture; label=CrossArchitecture; shift ;;
    --fex) engine=fex; label=FEX; shift ;;
    *) engine=rosetta; label=Rosetta ;;
esac
dest="$HOME/Applications/Ahwoo"
if [[ "$engine" == rosetta ]]; then
    dest="$HOME/Applications/Ahwoo (Rosetta)"
fi
mode=install
fail() { print -u2 -r -- "$1"; exit 1; }
usage() {
    print -r -- 'Usage: ./Install\ Ahwoo.command [--arm64 | --fex] [--verify-only | --check] [path/to/Ahwoo.tar.gz]'
    print 'Use --arm64 for CrossArchitecture or --fex to start with FEX. Omit both for Rosetta.'
}

case "${1:-}" in
    --verify-only) mode=verify; shift ;;
    --check) mode=check; shift ;;
    --help|-h) usage; exit 0 ;;
    -*) usage; exit 2 ;;
esac
(( $# <= 1 )) || { usage; exit 2; }
if [[ $mode != verify && ( -e "$dest" || -L "$dest" ) ]]; then
    fail "Nothing changed. $dest already exists. Open Ahwoo.app there or back up and move that folder before reinstalling."
fi
if (( $# == 1 )); then
    input="${1:a}"
else
    input=$(/usr/bin/osascript -e 'POSIX path of (choose file with prompt "Choose the original Ahwoo Linux x64 archive (Ahwoo.tar.gz)")') || exit 1
fi
[[ -f "$input" && -r "$input" ]] || fail 'Select a readable Linux x64 .tar.gz file.'
work=$(mktemp -d /private/tmp/ahwoo-install.XXXXXXXX)
cleanup() {
    if [[ "$work" == /private/tmp/ahwoo-install.???????? ]]; then
        /bin/rm -rf -- "$work"
    fi
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
if [[ -n "${AHWOO_FEX_ARCHIVE:-}" ]]; then
    AHWOO_FEX_ARCHIVE="${AHWOO_FEX_ARCHIVE:a}"
fi
cd "$work"
cp "$input" Ahwoo.tar.gz
actual=$(shasum -a 256 Ahwoo.tar.gz)
version=$(awk -v digest="${actual%% *}" 'NF == 2 && $2 == digest {print $1; exit}' "$project/launchers.txt")
if [[ -z "$version" ]]; then
    print -u2 -r -- "Received SHA-256: ${actual%% *}"
    fail 'Unsupported or damaged archive. Download the latest installer and check launchers.txt. No client files were executed.'
fi
print -r -- "Verified Ahwoo Linux x64 $version."
print "Selected translator: $label"
[[ $mode != verify ]] || exit 0

[[ $(sysctl -n hw.optional.arm64) == 1 ]] || fail 'This installer requires an Apple silicon Mac.'
xcode-select -p >/dev/null 2>&1 && xcrun --find clang >/dev/null 2>&1 ||
    fail 'Install the Apple Command Line Tools with xcode-select --install and retry.'
if [[ "$engine" != rosetta ]]; then
    macos=$(sw_vers -productVersion)
    [[ $(uname -m) == arm64 && ${macos%%.*} -ge 27 ]] ||
        fail 'MetalSharp Wine needs an ARM64 terminal on macOS 27 or newer.'
    print "Installing ARM64 Wine with $label in a separate Ahwoo folder."
else
    arch -x86_64 /usr/bin/true 2>/dev/null ||
        fail 'Wine needs Rosetta. On a supported Mac, run softwareupdate --install-rosetta in Terminal and follow the prompts.'
fi

print '1/4   Downloading the build tools, runtimes, graphics libraries and Wine…'
while read -r expected file url; do
    [[ "$file" == [a-z]##.* && "$file" != */* && "$url" == https://* ]] || fail 'Invalid dependencies.txt entry.'
    [[ "$engine" != rosetta && "$file" == wine.tar.xz ]] && continue
    [[ "$engine" == rosetta && ( "$file" == fex.zip || "$file" == macdriver.tar.gz ) ]] && continue
    print -r -- "      ${url:t}"
    if [[ "$file" == fex.zip && -n "${AHWOO_FEX_ARCHIVE:-}" ]]; then
        cp "$AHWOO_FEX_ARCHIVE" "$file"
    else
        curl -q --proto '=https' --proto-redir '=https' --connect-timeout 30 --retry 3 -fsSL "$url" -o "$file" ||
            fail "Could not download $file. Check your connection and retry."
    fi
    print -r -- "$expected  $file" | shasum -a 256 -c - --quiet ||
        fail "Checksum mismatch for $file. Check for an updated installer."
done < "$project/dependencies.txt"

print '2/4   Building the Mac launcher and adapting a local copy of the desktop client…'
/bin/zsh -f "$project/src/build.zsh" "$work" "$engine"

print '3/4   Checking the launcher and game Play buttons…'
root="$work/install/.ahwoo-mac"
app="$work/install/Ahwoo.app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/AhwooMac" --check
CFFIXED_USER_HOME="$root/home" TMPDIR="$root/tmp/" "$root/dotnet/dotnet" exec \
    --runtimeconfig "$root/client/ahwoo_client.runtimeconfig.json" \
    --depsfile "$root/client/ahwoo_client.deps.json" "$root/client/Check.dll" --preflight
mv "$root/client/Check.dll" "$work/"
if [[ "$engine" != rosetta ]]; then
    ditto -x -k fex.zip "$root/wine"
    codesign --verify --strict --deep "$root/wine/MetalSharp-Wine.app"
    print '      Building the Mac driver for Command-click in Torpedia…'
    /bin/zsh -f "$project/src/mac-driver.zsh" "$root/wine" "$work/macdriver.tar.gz"
else
    tar -xf wine.tar.xz -C "$root/wine"
fi

# Wine records the absolute paths of its user directories. Initialise it in place.
mkdir -p "$HOME/Applications"
mkdir "$dest" || fail "Refusing to overwrite $dest."
incomplete=1
finish_install() {
    if (( incomplete )); then
        local saved="$dest.incomplete-${work:t}"
        if [[ ! -e "$saved" && ! -L "$saved" ]] && mv "$dest" "$saved"; then
            print -u2 -r -- "Setup stopped. Incomplete files are at $saved"
        fi
    fi
    cleanup
}
trap finish_install EXIT
mv "$root" "$app" "$work/install/Ahwoo-Mac" "$dest/"
root="$dest/.ahwoo-mac"
print '4/4   Creating the Wine profile and checking Windows .NET 10…'
(
    source "$dest/Ahwoo-Mac/wine.zsh"
    configure_torpedia_wine "$root"
    cd "$root"
    WINEDLLOVERRIDES='mscoree,mshtml=' "$wine_bin/wine" wineboot -i
    "$wine_bin/wineserver" -w
    dir="$WINEPREFIX/drive_c/$runtime_dir"
    mkdir -p "$dir"
    unzip -q "$work/win.zip" -d "$dir"
    if [[ $engine != rosetta ]]; then
        enable_ahwoo_driver || fail 'Could not enable the Torpedia Command-click driver.'
        trace="$root/tmp/$engine-check.log"
        WINEDEBUG=-all,+loaddll "$wine_bin/wine" 'C:\Program Files\dotnet\x64\dotnet.exe' --info >"$trace" 2>&1 ||
            fail "Could not start Windows x64 .NET using $label. See tmp/$engine-check.log."
        verify_arm64_runtime "$engine" "$trace" ||
            fail "Could not verify $label running Windows x64 .NET. See tmp/$engine-check.log."
        print "Verified ARM64 Wine loaded $label for Windows x64 .NET."
    else
        "$wine_bin/wine" 'C:\Program Files\dotnet\dotnet.exe' --list-runtimes | grep -F 'Microsoft.NETCore.App 10.0.16'
    fi
    "$wine_bin/wineserver" -w
    [[ "$WINEPREFIX/drive_c/users/$(id -un)/Documents" -ef "$HOME/Documents" ]] || fail 'Wine did not link the private Documents folder.'
)
ln -s '.ahwoo-mac/wine-home/Documents/My Games/Torpedia/Saves' "$dest/Saves"
incomplete=0
print -r -- "Ready. Your launcher is $dest/Ahwoo.app"
if [[ $mode == install ]]; then
    print 'In Ahwoo, sign in, select Torpedia or Kitten Space Agency, click Install and then Play.'
    cd "$dest"
    open "$dest/Ahwoo.app"
fi
