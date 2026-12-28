#!/bin/bash
# One long run in one go, in a container of its own. Results in long/<name>
#   long.sh core <name> <frames> [key=value ...]     as for tb; the core's own 60.6 Hz unless rate=1
#   long.sh mame <name> <frames> [VAR=value ...]     as for cap.lua; 60 Hz
# R = folder with suprridr.zip, I = its image from make_rom.py, TB = the bench
cd "$(dirname "$0")/.." || exit 1
R=${R:-../roms} I=${I:-../roms/suprridr.bin} TB=${TB:-sim/obj/tb}
k=$1 n=$2 f=$3; shift 3; mkdir -p "long/$n"
D="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -v $(realpath "$R"):/roms:ro -w /w"
if [ "$k" = core ]; then
  $D --entrypoint "/w/$TB" jtsim-flip2 "/roms/$(basename "$I")" "$f" "long/$n/r" first=300 every=300 ev="long/$n/events.log" log="long/$n/writes.log" progress=600 "$@" 2>&1 | tee "long/$n/out.txt"
else
  E=(); for a in "$@"; do E+=(-e "$a"); done
  $D "${E[@]}" -e MAME=/usr/games/mame -e LIMIT=20000 -e EV=1 -e FIRST=300 -e EVERY=300 -e LAST="$f" --entrypoint bash mame-trixie sim/mame.sh /roms suprridr "long/$n"
  cat "long/$n/totals.txt"
fi
