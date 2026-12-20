#!/bin/zsh -f
# Offline checks. Optionally supply an official archive to test the positive case.
set -eu
setopt pipefail
umask 077
repo="${0:A:h:h}"
installer="$repo/Install Ahwoo.command"
arm_installer="$repo/Install Ahwoo ARM64.command"
temp=$(mktemp -d /private/tmp/ahwoo-test.XXXXXXXX)
trap '[[ "$temp" == /private/tmp/ahwoo-test.???????? ]] && /bin/rm -rf -- "$temp"' EXIT
export HOME="$temp/Test User"
mkdir -p "$HOME"
for script in "$installer" "$arm_installer" "$repo/src/"*.zsh "$repo/src/"*.command; do
    zsh -n "$script"
done
plutil -lint "$repo/src/Info.plist"
[[ $(plutil -extract CFBundleDisplayName raw "$repo/src/Info.plist") == Ahwoo ]]
"$installer" --help
expect_failure() {
    local pattern="$1"
    shift
    if "$installer" "$@" > "$temp/output" 2>&1; then
        print -u2 'Expected installer to fail'
        exit 1
    fi
    grep -Fq "$pattern" "$temp/output" || { cat "$temp/output"; exit 1; }
}
expect_failure 'Select a readable' --verify-only "$temp/missing.tar.gz"
print 'invalid archive' > "$temp/Bad launcher.tar.gz"
expect_failure 'Unsupported or damaged archive' --check "$temp/Bad launcher.tar.gz"
expect_failure 'Unsupported or damaged archive' --arm64 --check "$temp/Bad launcher.tar.gz"
expect_failure 'Unsupported or damaged archive' --fex --check "$temp/Bad launcher.tar.gz"
expect_failure 'Usage:' --arm64 --fex --check "$temp/Bad launcher.tar.gz"
[[ ! -e "$HOME/Applications" ]]
if (( $# == 1 )); then
    cp "${1:a}" "$temp/Good launcher.tar.gz"
    "$installer" --verify-only "$temp/Good launcher.tar.gz" | grep -Fx 'Selected translator: Rosetta'
    "$arm_installer" --verify-only "$temp/Good launcher.tar.gz" | grep -Fx 'Selected translator: CrossArchitecture'
    "$installer" --fex --verify-only "$temp/Good launcher.tar.gz" | grep -Fx 'Selected translator: FEX'
    cmp "${1:a}" "$temp/Good launcher.tar.gz"
fi
regular="$HOME/Applications/Ahwoo (Rosetta)"
arm="$HOME/Applications/Ahwoo"
mkdir -p "$regular"
print 'preserve' > "$regular/sentinel"
expect_failure 'already exists' --check "$temp/Bad launcher.tar.gz"
expect_failure 'Unsupported or damaged archive' --fex --check "$temp/Bad launcher.tar.gz"
expect_failure 'Unsupported or damaged archive' --arm64 --check "$temp/Bad launcher.tar.gz"
mkdir -p "$arm"
print 'separate' > "$arm/sentinel"
expect_failure 'already exists' --arm64 --check "$temp/Bad launcher.tar.gz"
expect_failure 'already exists' --fex --check "$temp/Bad launcher.tar.gz"
grep -qx preserve "$regular/sentinel"
grep -qx separate "$arm/sentinel"
(
    source "$repo/src/wine.zsh"
    # A successful .NET invocation alone cannot establish which translator loaded.
    trace="$temp/runtime.log"
    print -r 'Loaded L"C:\\wine\\libcrossarchitecture.dll" at 00000000: builtin' > "$trace"
    print -r '  RID: win-x64' ' ' >> "$trace"
    print -r '  Microsoft.NETCore.App 10.0.16 [C:\Program Files\dotnet\x64]' >> "$trace"
    verify_arm64_runtime crossarchitecture "$trace"
    if verify_arm64_runtime fex "$trace"; then exit 1; fi
    sed 's/libcrossarchitecture/libarm64ecfex/' "$trace" > "$temp/fex.log"
    verify_arm64_runtime fex "$temp/fex.log"
    if verify_arm64_runtime crossarchitecture "$temp/fex.log"; then exit 1; fi
    sed 's/win-x64/win-arm64/' "$trace" > "$temp/wrong-rid.log"
    if verify_arm64_runtime crossarchitecture "$temp/wrong-rid.log"; then exit 1; fi
    fixture="$temp/Fake installation"
    root="$fixture/.ahwoo-mac"
    picker="$fixture/Ahwoo-Mac/Choose Translator.command"
    mkdir -p "$fixture/Ahwoo-Mac"
    cp "$repo/src/Choose Translator.command" "$picker"
    bin="$root/wine/Wine Devel.app/Contents/Resources/wine/bin"
    mkdir -p "$bin"
    touch "$bin"/{wine,wineserver}
    chmod 700 "$bin"/{wine,wineserver}
    print rosetta > "$root/wine/engine"
    if "$picker" crossarchitecture 2>/dev/null; then exit 1; fi
    grep -qx rosetta "$root/wine/engine"
    export WINEDLLPATH=stale AHWOO_PASSTHROUGH_CMD_CLICK=1
    configure_torpedia_wine "$root"
    [[ -z ${WINEDLLPATH:-} && -z ${AHWOO_PASSTHROUGH_CMD_CLICK:-} ]]
    [[ "$wine_bin" == "$bin" && "$runtime_dir" == 'Program Files/dotnet' ]]
    # Simulate a profile created before the alternative driver was available.
    (
        export WINEDLLPATH="$root/wine/ahwoo-driver"
        mkdir -p "$WINEDLLPATH/aarch64-unix"
        print driver > "$WINEDLLPATH/aarch64-unix/wineahwoo.so"
        print -r -- '#!/bin/sh' > "$bin/wine"
        print -r -- 'echo "$@" >> "$WINEPREFIX/calls"' >> "$bin/wine"
        windows="$WINEPREFIX/drive_c/windows"
        for folder in "$windows"/{system32,syswow64}; do
            mkdir -p "$folder"
            print "$folder" > "$folder/winemac.drv"
        done
        enable_ahwoo_driver
        grep -Fq '/v Graphics /t REG_SZ /d ahwoo,mac /f' "$WINEPREFIX/calls"
        for folder in "$windows"/{system32,syswow64}; do
            cmp "$folder/winemac.drv" "$folder/wineahwoo.drv"
        done
        print preserve > "$windows/syswow64/wineahwoo.drv"
        if enable_ahwoo_driver; then exit 1; fi
        grep -qx preserve "$windows/syswow64/wineahwoo.drv"
        [[ $(wc -l < "$WINEPREFIX/calls") -eq 1 ]]
    )
    # An unknown engine or missing ARM binaries must never fall back to Intel Wine.
    for engine in unknown fex crossarchitecture; do
        print "$engine" > "$root/wine/engine"
        if configure_torpedia_wine "$root" 2>/dev/null; then
            print -u2 "Unexpectedly accepted $engine"
            exit 1
        fi
    done
    "$picker" FEX
    grep -qx fex "$root/wine/engine"
    "$picker" CrossArchitecture
    if "$picker" bad-option 2>/dev/null; then exit 1; fi
    grep -qx crossarchitecture "$root/wine/engine"
)
print 'Offline checks passed.'
