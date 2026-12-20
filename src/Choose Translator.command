#!/bin/zsh -f
# Select the translator for future launches without changing the Wine profile.
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
root="${0:A:h:h}/.ahwoo-mac"
marker="$root/wine/engine"
current=$(<"$marker")
case "$current" in
    fex) label=FEX ;;
    crossarchitecture) label=CrossArchitecture ;;
    *) print -u2 'This option requires the ARM64 MetalSharp version of Ahwoo.'; exit 1 ;;
esac
next="${1:-}"
if [[ -z "$next" ]]; then
    next=$(osascript -e 'choose from list {"CrossArchitecture", "FEX"} with title "Ahwoo" with prompt "Choose the translator for the next Torpedia launch. Your saves stay in the same folder." default items {"'"$label"'"}')
    [[ "$next" != false ]] || exit 0
fi
case "${next:l}" in
    crossarchitecture|fex) next="${next:l}" ;;
    *) print -u2 'Choose crossarchitecture or fex.'; exit 1 ;;
esac
if [[ "$current" != "$next" ]]; then
    tmp=$(mktemp "$marker.XXXXXXXX")
    print -r -- "$next" > "$tmp"
    mv -f "$tmp" "$marker"
fi
print "Ahwoo will use $next on the next launch. If Torpedia is running, quit the game and use Play in Ahwoo."
