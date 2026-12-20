#!/bin/zsh -f
# Read-only snapshot of this user's current Ahwoo installation.
set -eu
setopt extendedglob
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
base="$HOME/Applications/Ahwoo"
wine="$base/.ahwoo-mac/wine/MetalSharp-Wine.app/"
game="$base/.ahwoo-mac/home/Games/Ahwoo/Torpedia/Torpedia.exe"
client="$base/Ahwoo.app/Contents/MacOS/AhwooMac"
integer running=0 translated=0 total=0
# macOS ps prints flags in hexadecimal. P_TRANSLATED is 0x00020000 in sys/proc.h.
snapshot=$(ps -axww -o pid=,flags=,comm=)
printf '%-7s  %-16s  %s\n' PID 'macOS process' Name
while read -r pid flags exe; do
    [[ "$flags" == [[:xdigit:]]## ]] || { print -u2 "Unknown process flags for $pid"; exit 1; }
    if (( (16#$flags & 0x20000) != 0 )); then (( ++total )); fi
    case "$exe" in
        "$client"|"$game"|"$wine"*|*.exe|*/wineserver|*/wine) ;;
        *) continue ;;
    esac
    libs=$(lsof -nP -a -p "$pid" -Fn 2>/dev/null || true)
    [[ "$exe" == "$client" || "$exe" == "$game" || "$exe" == "$wine"* || "$libs" == *"$wine"* ]] || continue
    kind='Native'
    if (( (16#$flags & 0x20000) != 0 )); then
        kind='Rosetta'
        translated=1
    fi
    name="${exe##*\\}"
    printf '%-7s  %-16s  %s\n' "$pid" "$kind" "${name:t}"
    if [[ "$exe" == "$game" ]]; then
        running=1
        if [[ "$libs" == *'/wineahwoo.so'* ]]; then
            print '         Mac driver loaded: Ahwoo (Command-click passes through)'
        elif [[ "$libs" == *'/winemac.so'* ]]; then
            print '         Mac driver loaded: stock MetalSharp (Command-click toggles cursor capture)'
        fi
        if [[ "$libs" == *'/CrossArchitecture.framework/'* && "$libs" == *'/libcrossarchitecture.dll'* ]]; then
            print '         Windows x64 translator loaded: Apple CrossArchitecture'
        elif [[ "$libs" == *'/libarm64ecfex.dll'* ]]; then
            print '         Windows x64 translator loaded: FEX'
        else
            print '         Could not identify the Windows translator. Try again at the menu.'
        fi
    fi
done <<< "$snapshot"
if (( ! running )); then
    print 'Torpedia is not running from ~/Applications/Ahwoo. Click Play there and run this again at the menu.'
elif (( ! translated )); then
    print 'No listed process has the macOS Rosetta translation flag.'
fi
print "Across the whole Mac, $total processes had the Rosetta translation flag at the time of this check."
print 'This snapshot cannot prove compatibility on a Mac without Rosetta.'
