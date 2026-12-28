#!/bin/bash
# mame.sh <zip folder> <set> <output folder>, with the settings of cap.lua in the environment
H=$(cd "$(dirname "$0")" && pwd); R=$(realpath "$1"); mkdir -p "$3"; export OUT=$(realpath "$3"); [ -n "$SCRIPT" ] && export SCRIPT=$(realpath "$SCRIPT")
cd "$OUT" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout "${LIMIT:-1500}" "${MAME:-mame}" "$2" -rompath "$R" -video none -sound none -nothrottle -wavwrite "$OUT/mame.wav" \
  -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$OUT/cfg" -nvram_directory "$OUT/nv" > mame.log 2>&1
