#!/bin/sh
# run_mame.sh <set> <rom folder> <output folder>, settings: see mame_log.lua
mkdir -p "$3"; H=$(cd "$(dirname "$0")" && pwd)
# the programs look at the service switch before a value from the script counts, so it goes into MAME's settings
case $1 in striv*) T=":DSW1 128 128 0"; [ $((0x${DSW:-FD00} & 0x8000)) = 0 ] || T=;; *) T=":DSW2 32 0 32"; [ $((0x${DSW:-0} & 0x20)) != 0 ] || T=;; esac
[ $1 = loverboy ] && T=
mkdir -p "$3/cfg"; rm -f "$3/cfg/$1.cfg"
if [ -n "$T" ]; then set -- "$@" $T; echo "<?xml version=\"1.0\"?><mameconfig version=\"10\"><system name=\"$1\"><input><port tag=\"$4\" type=\"DIPSWITCH\" mask=\"$5\" defvalue=\"$6\" value=\"$7\"/></input></system></mameconfig>" > "$3/cfg/$1.cfg"; fi
OUT=$3 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy /usr/games/mame $1 -rompath "$2" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$3/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/mame_log.lua" -cfg_directory "$3/cfg" -nvram_directory "$3/nv" > "$3/mame.out" 2>&1
tail -3 "$3/mame.out"
