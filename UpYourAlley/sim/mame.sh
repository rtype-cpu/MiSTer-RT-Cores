#!/bin/sh
# mame.sh <set> <rom folder> <output folder>, settings: see cap.lua. NV = battery RAM and 93C46 to start with (16512 bytes)
rm -rf "$3"; mkdir -p "$3/nv/$1"; H=$(cd "$(dirname "$0")" && pwd); M=$(command -v mame || echo /usr/games/mame)
[ -n "$NV" ] && { head -c 16384 "$NV" > "$3/nv/$1/battery"; tail -c 128 "$NV" > "$3/nv/$1/eeprom"; }
OUT=$3 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy $M $1 -rompath "$2" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$3/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$3/cfg" -nvram_directory "$3/nv" > "$3/mame.out" 2>&1
tail -1 "$3/mame.out"
