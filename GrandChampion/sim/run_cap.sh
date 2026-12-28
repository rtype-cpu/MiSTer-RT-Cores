#!/bin/bash
# One game in MAME: pictures, memory and writes.
# usage: run_cap.sh <folder with ROM zips> <output folder> <set> <script name> <frames>      EVERY=60 FIRST=60
H=$(cd "$(dirname "$0")" && pwd); R=$(realpath "$1"); mkdir -p "$2"; d=$(realpath "$2")/$3/$4
rm -rf "$d"; mkdir -p "$d"; cd "$d" || exit 1
[ -f "$H/scripts/$4.txt" ] && export SCRIPT=$H/scripts/$4.txt
OUT=$d LAST=$5 HOME=$d SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 900 "${MAME:-/usr/games/mame}" "$3" -rompath "$R" -video none -sound none -nothrottle \
  -wavwrite "$d/mame.wav" -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$d/cfg" -nvram_directory "$d/nv" > mame.log 2>&1
echo "$3 $4: $(ls | grep -c _pix) pictures, $(wc -l < writes.txt) writes; $(grep -E 'speed|rror' mame.log | tail -2 | tr '\n' ' ')"
