#!/bin/zsh -f
# Build a private native KSA app from Ahwoo's Windows download on first Play.
set -eu
setopt pipefail
umask 077
ulimit -c 0
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
unset CFFIXED_USER_HOME DOTNET_ROOT DOTNET_ROOT_ARM64 DOTNET_ROOT_X64 DOTNET_CLI_HOME
unset XDG_CONFIG_HOME XDG_STATE_HOME XDG_RUNTIME_DIR XDG_DATA_HOME
unset AHWOO_BOOTSTRAPPER_PATH AHWOO_LAUNCHED_VIA_BOOTSTRAPPER AHWOO_CM_CREDENTIAL_STORE
root="${0:A:h:h}/.ahwoo-mac"
game="$root/home/Games/Ahwoo/Kitten Space Agency"
cache="$root/ksa"
app="$cache/Kitten Space Agency.app"
log="$root/tmp/ksa.log"
version=2026.12.16.6121
port=6121.1
digest=98fb28d9e0952f65c0d718aa2aa17ca6eb3c77785597d7b50d299af80c1564fa
url="https://github.com/renancamm/ksa-macos-port/releases/download/v$port/ksa-macos-port-v$port.zip"
mkdir -p "$cache"
cd "$cache"
shlock -f "$cache/prepare.lock" -p $$ || exit 1
stage=''
mode="${1:-}"
finish() {
    local code="$1"
    [[ -z "$stage" || "$stage" != "$cache"/build.???????? ]] || /bin/rm -rf -- "$stage"
    /bin/rm -f "$cache/prepare.lock"
    if (( code != 0 )) && [[ "$mode" != --prepare-only ]]; then
        osascript -e 'display alert "KSA could not start" message "Check your Windows x64 installation and KSA version. See .ahwoo-mac/tmp/ksa.log in your Ahwoo folder for details."' || true
    fi
}
trap 'finish $?' EXIT
trap 'exit 1' INT TERM HUP
exec > "$log" 2>&1
os=$(sw_vers -productVersion)
[[ $(uname -m) == arm64 && ${os%%.*} -ge 26 ]] || {
    print -u2 'KSA requires Apple silicon and macOS 26 or later.'
    exit 1
}
helper=("$root/dotnet/dotnet" exec --runtimeconfig "$root/client/ahwoo_client.runtimeconfig.json"
                 "$root/client/PrepareKsa.dll" "$version")
key=$("${helper[@]}")
if [[ -x "$app/Contents/MacOS/KSA" && -s "$app/Contents/Resources/KSA.dll" &&
      -f "$cache/build-id" && $(<"$cache/build-id") == "$port-$key" ]]; then
    print "Using existing KSA $version, Mac port $port."
else
    stage=$(mktemp -d "$cache/build.XXXXXXXX")
    [[ -d "$game/Content" && ! -L "$game" && -z $(find "$game/Content" -type l -print -quit) ]] || {
        print -u2 'Missing or linked KSA content. Verify your game files in Ahwoo.'
        exit 1
    }
    mkdir "$stage/game"
    "${helper[@]}" "$stage/game"
    cp -cR "$game/Content" "$stage/game/"
    curl -q --proto '=https' --proto-redir '=https' --connect-timeout 30 --max-time 300 --retry 2 -fsSL "$url" -o "$stage/port.zip"
    print -r -- "$digest  $stage/port.zip" | shasum -a 256 -c -
    ditto -xk "$stage/port.zip" "$stage/port"
    [[ $("${helper[@]}") == "$key" ]] || { print -u2 'KSA changed during setup. Retry Play.'; exit 1; }
    "$stage/port/ksa-macos-port/port.sh" --app "$app" "$stage/game"
    [[ $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]]
    [[ $(lipo -archs "$app/Contents/MacOS/KSA") == arm64 ]]
    print -r -- "$port-$key" > "$cache/build-id"
fi
if [[ "$mode" != --prepare-only ]]; then
    open -W "$app"
fi
