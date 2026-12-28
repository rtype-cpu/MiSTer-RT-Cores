#!/bin/bash
# mame.sh <folder with ROM zips> <output folder>   settings: see cap.lua
R=$(realpath "$1"); rm -rf "$2"; mkdir -p "$2"; O=$(realpath "$2"); H=$(cd "$(dirname "$0")" && pwd)
[ -n "$SCRIPT" ] && export SCRIPT=$(realpath "$SCRIPT")
cd "$O" && OUT=$O SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout ${LIMIT:-1500} "${MAME:-mame}" metlfrzr -rompath "$R" -video none -sound none -nothrottle \
  -wavwrite "$O/mame.wav" -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$O/cfg" -nvram_directory "$O/nv" > "$O/mame.out" 2>&1
tail -${LINES_SHOWN:-2} "$O/mame.out"
