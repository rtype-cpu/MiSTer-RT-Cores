#!/bin/sh
# run_mame.sh <rom folder> <output folder>, MAME: program (default mame), settings: see mame_log.lua
mkdir -p "$2"; H=$(cd "$(dirname "$0")" && pwd)
OUT=$2 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy ${MAME:-mame} ssingles -rompath "$1" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$2/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/mame_log.lua" -cfg_directory "$2/cfg" -nvram_directory "$2/nv" -snapshot_directory / > "$2/mame.out" 2>&1
tail -3 "$2/mame.out"
