#!/bin/sh
# run_mame.sh <set> <rom folder> <output folder>, MAME: program (default mame), settings: see mame_log.lua
mkdir -p "$3"; H=$(cd "$(dirname "$0")" && pwd)
OUT=$3 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy ${MAME:-mame} $1 -rompath "$2" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$3/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/mame_log.lua" -cfg_directory "$3/cfg" -nvram_directory "$3/nv" -snapshot_directory / > "$3/mame.out" 2>&1
tail -3 "$3/mame.out"
