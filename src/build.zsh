#!/bin/zsh -f
# Internal build phase. Only run in the installer's fresh temporary directory.
set -eu
setopt pipefail
umask 077
src="${0:A:h}"
work="${1:?Missing temporary directory}"
[[ "$work" == /private/tmp/ahwoo-install.???????? && "$PWD" == "$work" && -f Ahwoo.tar.gz ]] || exit 2

root="$work/install/.ahwoo-mac"
bundle="$work/install/Ahwoo.app/Contents"
mkdir -p "$bundle"/{MacOS,Resources} install/Ahwoo-Mac tools app/Service managed/ahwoo_client
mkdir -p "$root"/{dotnet,client/Assets,wine,tmp,home/{Library/'Application Support',state,data,run,config,Games/Ahwoo},wine-home/{Documents/'My Games'/Torpedia/Saves,tmp}}
mkdir -p temp-home/{Library/'Application Support',state,data,run,config}
export HOME="$work/temp-home" CFFIXED_USER_HOME="$work/temp-home" TMPDIR="$work/"
export XDG_CONFIG_HOME="$HOME/config" XDG_STATE_HOME="$HOME/state" XDG_DATA_HOME="$HOME/data" XDG_RUNTIME_DIR="$HOME/run"
export DOTNET_ROOT="$root/dotnet" DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1

tar -xzf mac.tar.gz -C "$DOTNET_ROOT"
tar -xzf Ahwoo.tar.gz ahwoo/ahwoo ahwoo/Service/ahwoo_service
unzip -q compiler.zip 'tasks/netcore/bincore/*' -d tools
unzip -p cecil.zip lib/netstandard2.0/Mono.Cecil.dll >tools/Mono.Cecil.dll
dotnet="$DOTNET_ROOT/dotnet"
compiler=("$dotnet" tools/tasks/netcore/bincore/csc.dll -nologo -nostdlib -deterministic -optimize+)
for f in "$DOTNET_ROOT"/shared/Microsoft.NETCore.App/10.0.16/*.dll; do compiler+=("-r:$f"); done
echo '{"runtimeOptions":{"tfm":"net10.0","framework":{"name":"Microsoft.NETCore.App","version":"10.0.16"}}}' > tools/tools.runtimeconfig.json
run_tool=("$dotnet" exec --runtimeconfig tools/tools.runtimeconfig.json)
"${compiler[@]}" -out:tools/Stage.dll "$src/Stage.cs"
"${run_tool[@]}" tools/Stage.dll ahwoo/ahwoo ahwoo app
"${run_tool[@]}" tools/Stage.dll ahwoo/Service/ahwoo_service ahwoo_service app/Service

# Compile against this user's bootstrapper and use its updater once.
"${compiler[@]}" -out:app/Fetch.dll -r:app/Ahwoo.Bootstrapper.Contracts.dll "$src/Fetch.cs"
export AHWOOROOT="$work/app"
"$dotnet" exec --runtimeconfig app/ahwoo.runtimeconfig.json app/Fetch.dll fetch > fetch.log 2>&1 || {
    print -u2 'Ahwoo could not fetch its desktop client. Check your connection and launcher version.'
    exit 1
}
client="$HOME/Library/Application Support/Ahwoo/Client/Ahwoo Client"
"${run_tool[@]}" tools/Stage.dll "$client/ahwoo_client" ahwoo_client "$root/client"
cp "$client/Assets/ahwoo.png" "$root/client/Assets/"
mv "$root/client/"{Avalonia.Native,AhwooDesktopClient}.dll managed/ahwoo_client/
"${compiler[@]}" -out:"$root/client/GameBridge.dll" -target:library "$src/GameBridge.cs"
"${compiler[@]}" -out:"$root/client/PrepareKsa.dll" "$src/PrepareKsa.cs"
"${compiler[@]}" -out:tools/Adapt.dll -r:tools/Mono.Cecil.dll "$src/Adapt.cs"
"${run_tool[@]}" tools/Adapt.dll "$root/client"
"${compiler[@]}" -out:"$root/client/Check.dll" -r:"$root/client/AhwooDesktopClient.dll" \
    -r:"$root/client/Ahwoo.Bootstrapper.Contracts.dll" "$src/Check.cs"
unzip -p avalonia.zip runtimes/osx/native/libAvaloniaNative.dylib >"$root/client/libAvaloniaNative.dylib"
unzip -p harfbuzz.zip runtimes/osx/native/libHarfBuzzSharp.dylib >"$root/client/libHarfBuzzSharp.dylib"
unzip -p skia.zip runtimes/osx/native/libSkiaSharp.dylib >"$root/client/libSkiaSharp.dylib"

cp "$src/Play Torpedia.command" "$src/Play KSA.command" "$src/wine.zsh" install/Ahwoo-Mac/
print -r -- "${2:-rosetta}" > "$root/wine/engine"
chmod 700 'install/Ahwoo-Mac/Play Torpedia.command' 'install/Ahwoo-Mac/Play KSA.command'
cp "$src/Info.plist" "$bundle/"
if [[ "${2:-rosetta}" != rosetta ]]; then
    cp "$src/Choose Translator.command" "$src/Verify Ahwoo.command" install/Ahwoo-Mac/
    chmod 700 'install/Ahwoo-Mac/Choose Translator.command' 'install/Ahwoo-Mac/Verify Ahwoo.command'
    plutil -replace CFBundleIdentifier -string local.ahwoo.torpedia.fex "$bundle/Info.plist"
fi
clang -arch arm64 -mmacosx-version-min=12.0 -fobjc-arc -framework Cocoa "$src/Host.m" -o "$bundle/MacOS/AhwooMac"
# Use the desktop client's own icon locally. No artwork is shipped in this repository.
sips -s format icns "$root/client/Assets/ahwoo.png" --out "$bundle/Resources/Ahwoo.icns" >/dev/null
codesign --force --sign - "$bundle:h"
