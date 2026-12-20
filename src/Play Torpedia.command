#!/bin/zsh -f
set -eu
umask 077
root="${0:A:h:h}/.ahwoo-mac"
source "${0:A:h}/wine.zsh"
configure_torpedia_wine "$root"
cd "$root/home/Games/Ahwoo/Torpedia"
[[ -s Torpedia.exe && -d Content ]] || { echo "Missing Torpedia"; exit 1; }
exec "$wine_bin/wine" "$PWD/Torpedia.exe" > "$root/tmp/torpedia.log" 2>&1
