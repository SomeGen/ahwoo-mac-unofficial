# Sourced by both setup and Play. Select the engine recorded at install time.
configure_torpedia_wine() {
    local base="$1" program selected
    selected=$(<"$base/wine/engine") || return 1
    export HOME="$base/wine-home" CFFIXED_USER_HOME="$base/wine-home" TMPDIR="$base/wine-home/tmp/"
    export WINEPREFIX="$base/prefix" WINEDEBUG=-all MVK_CONFIG_LOG_LEVEL=1
    export PATH=/usr/bin:/bin:/usr/sbin:/sbin
    unset DOTNET_ROOT DOTNET_ROOT_ARM64 DOTNET_ROOT_X64 DOTNET_CLI_HOME
    unset WINEDLLOVERRIDES WINEARCH WINELOADER WINESERVER WINEDLLPATH AHWOO_PASSTHROUGH_CMD_CLICK
    unset XDG_CONFIG_HOME XDG_STATE_HOME XDG_RUNTIME_DIR XDG_DATA_HOME
    unset AHWOO_BOOTSTRAPPER_PATH AHWOO_LAUNCHED_VIA_BOOTSTRAPPER AHWOO_CM_CREDENTIAL_STORE
    unset VK_DRIVER_FILES VK_ICD_FILENAMES METALSHARP_CROSSARCHITECTURE SharpVK_Switch
    case "$selected" in
        rosetta)
            local wine_root="$base/wine/Wine Devel.app/Contents/Resources/wine"
            wine_bin="$wine_root/bin"
            runtime_dir='Program Files/dotnet'
            export VK_DRIVER_FILES="$wine_root/share/vulkan/icd.d/MoltenVK_icd.json"
            ;;
        fex|crossarchitecture)
            wine_bin="$base/wine/MetalSharp-Wine.app/Contents/MacOS"
            # The x64 apphost detects Windows ARM64 and searches this subdirectory.
            runtime_dir='Program Files/dotnet/x64'
            export GRAPHICS_BACKEND=wine
            if [[ -f "$base/wine/ahwoo-driver/aarch64-unix/wineahwoo.so" ]]; then
                export WINEDLLPATH="$base/wine/ahwoo-driver"
                export AHWOO_PASSTHROUGH_CMD_CLICK=1
            fi
            if [[ "$selected" == crossarchitecture ]]; then
                export METALSHARP_CROSSARCHITECTURE=1
            fi
            for program in wine wineserver; do
                [[ $(/usr/bin/lipo -archs "$wine_bin/$program") == arm64 ]] || {
                    print -u2 "Expected the ARM64 MetalSharp $program."
                    return 1
                }
            done
            ;;
        *) print -u2 'Unknown Wine engine. Check the installation.'; return 1 ;;
    esac
    [[ -x "$wine_bin/wine" && -x "$wine_bin/wineserver" ]] || {
        print -u2 'Missing Wine installation.'
        return 1
    }
    export PATH="$wine_bin:$PATH"
}

# Wine also needs a Windows-side alias in each system directory. An existing
# prefix can silently fall back to the stock Mac driver if these are absent.
enable_ahwoo_driver() {
    local folder
    [[ -s "$WINEDLLPATH/aarch64-unix/wineahwoo.so" ]] || return 1
    for folder in "$WINEPREFIX/drive_c/windows/"{system32,syswow64}; do
        if [[ ! -e "$folder/wineahwoo.drv" ]]; then
            cp -n "$folder/winemac.drv" "$folder/wineahwoo.drv" || return 1
        fi
        cmp -s "$folder/winemac.drv" "$folder/wineahwoo.drv" || return 1
    done
    "$wine_bin/wine" reg add 'HKCU\Software\Wine\Drivers' /v Graphics /t REG_SZ /d 'ahwoo,mac' /f
}

# Check the loaded DLL, since Wine can fall back to another translator.
verify_arm64_runtime() {
    local engine="$1" trace="$2" dll
    case "$engine" in
        crossarchitecture) dll=libcrossarchitecture ;;
        fex) dll=libarm64ecfex ;;
        *) return 1 ;;
    esac
    grep -Eiq "Loaded.*[\\\\/]${dll}\\.dll\"" "$trace" &&
        grep -Eq 'RID:[[:space:]]+win-x64[[:space:]]*$' "$trace" &&
        grep -Fq 'Microsoft.NETCore.App 10.0.16' "$trace"
}
