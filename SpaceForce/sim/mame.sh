#!/bin/bash
# mame.sh <folder with ROM zips> <set> <output folder>   settings: see cap.lua
# MAME= the program, built with mame_reference.patch (it writes sn.log)
R=$(realpath "$1"); s=$2; rm -rf "$3"; mkdir -p "$3"; O=$(realpath "$3"); H=$(cd "$(dirname "$0")" && pwd)
[ -n "$SCRIPT" ] && export SCRIPT=$(realpath "$SCRIPT")
cd "$O" && OUT=$O HOME=$O SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 900 "${MAME:-mame}" "$s" -rompath "$R" -video none -sound none -nothrottle \
  -wavwrite "$O/mame.wav" -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$O/cfg" -nvram_directory "$O/nv" > "$O/mame.out" 2>&1
tail -2 "$O/mame.out"
