#!/bin/sh
# mame.sh <set> <rom folder> <output folder>, settings: see cap.lua, NV = battery RAM to start with
rm -rf "$3"; mkdir -p "$3/nv/$1"; H=$(cd "$(dirname "$0")" && pwd); M=$(command -v mame || echo /usr/games/mame)
[ -n "$NV" ] && cp "$NV" "$3/nv/$1/nvram"
OUT=$3 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy $M $1 -rompath "$2" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$3/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$3/cfg" -nvram_directory "$3/nv" > "$3/mame.out" 2>&1
tail -3 "$3/mame.out"
