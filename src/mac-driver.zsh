#!/bin/zsh -f
# Compile the Mac side of MetalSharp 17's display driver outside its signed app.
# The installer verifies the source archive before running this in a fresh directory.
set -eu
setopt pipefail
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
wine="${1:a}"
archive="${2:a}"
contents="$wine/MetalSharp-Wine.app/Contents"
lib="$contents/lib/wine/aarch64-unix"
driver="$wine/ahwoo-driver"
mkdir mac-build
cd mac-build
tar -xzf "$archive" --strip-components 1 'MetalSharp-Wine-*/include' 'MetalSharp-Wine-*/dlls/winemac.drv' 'MetalSharp-Wine-*/COPYING.LIB'

# Preserve normal Command key handling. Only skip the cursor capture shortcut.
file=dlls/winemac.drv/cocoa_app.m
sed '/static BOOL command_click_toggles_confinement(NSEvent\* event)/,+1 { /{/a\
        if (getenv("AHWOO_PASSTHROUGH_CMD_CLICK")) return FALSE;
}' "$file" > patched.m
[[ $(grep -c AHWOO_PASSTHROUGH_CMD_CLICK patched.m) == 1 ]] || {
    print -u2 'Unexpected MetalSharp mouse handler. Check the pinned Wine source.'
    exit 1
}
mv patched.m "$file"

# Build just the Unix driver. The signed distribution supplies widl and the PE side.
mkdir obj
print '#define __WINE_CONFIG_H 1' > obj/config.h
for header in comcat docobj exdisp msxml oaidl objectarray objidl objidlbase ocidl oleidl \
              propidl propsys servprov shldisp shobjidl shobjidl_core shtypes \
              structuredquerycondition unknwn urlmon wtypes wtypesbase; do
    "$contents/MacOS/widl" -Iinclude -h -o "obj/$header.h" "include/$header.idl"
done
sources=(dlls/winemac.drv/*.m $(grep -l 'pragma makedep unix' dlls/winemac.drv/*.c))
[[ ${#sources} == 29 ]] || {
    print -u2 'Unexpected number of Mac driver source files. Check the pinned Wine source.'
    exit 1
}
printf '%s\n' "${sources[@]}" | xargs -n 1 -P 4 sh -c '
    clang -arch arm64 -mmacosx-version-min=15.0 -O2 -Wno-deprecated-declarations \
        -fPIC -fvisibility=hidden -D__WINESRC__ -DWINE_UNIX_LIB \
        -Iobj -Iinclude -Idlls/winemac.drv -c "$1" -o "obj/${1##*/}.o"
' _
mkdir -p "$driver"/{aarch64-unix,aarch64-windows,i386-windows}
clang -arch arm64 -mmacosx-version-min=15.0 -dynamiclib -install_name @rpath/wineahwoo.so \
    -Wl,-rpath,@loader_path/../../MetalSharp-Wine.app/Contents/lib/wine/aarch64-unix \
    -o "$driver/aarch64-unix/wineahwoo.so" obj/*.o "$lib/ntdll.so" "$lib/win32u.so" \
    -framework Accelerate -framework AppKit -framework Carbon -framework CoreVideo \
    -framework Foundation -weak_framework GameController -framework IOKit -framework IOSurface \
    -framework Metal -framework OpenGL -framework QuartzCore -framework Security
codesign --verify --strict "$driver/aarch64-unix/wineahwoo.so"
for arch in aarch64-windows i386-windows; do
    ln -s "../../MetalSharp-Wine.app/Contents/lib/wine/$arch/winemac.drv" "$driver/$arch/wineahwoo.drv"
    [[ -s "$driver/$arch/wineahwoo.drv" ]] || exit 1
done
cp COPYING.LIB "$driver/"
