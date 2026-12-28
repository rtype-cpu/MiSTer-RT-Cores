#!/bin/bash
# capture.sh name set [VAR=value ...]   needs MAME; ROMS=folder with the zips, CAPS=output folder
d=${CAPS:-$HOME/hc/caps}/$1; s=$2; shift 2; mkdir -p "$d"
here=$(cd "$(dirname "$0")" && pwd); cd "$d" || exit 1
env OUT="$d" SDL_VIDEODRIVER=dummy "$@" /usr/games/mame "$s" -rompath "${ROMS:-$HOME/hc/roms}" -video none -sound none $WAV -nothrottle -skip_gameinfo \
	-autoboot_script "$here/${LUA:-capture.lua}" -autoboot_delay 0 -norotate -nvram_directory "$d/nv" -cfg_directory "$d/cfg" > log.txt 2>&1
echo "$d $(ls | wc -l) files"; grep -iE 'error|speed' log.txt | head -3
