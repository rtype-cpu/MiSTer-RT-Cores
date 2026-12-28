#!/bin/sh
# run_mame.sh <out> <seconds> [more options]; PRED_RAW, PRED_LOG, SCRIPT, SNAPS are read by the driver copy and mame_log.lua
O=$1; S=$2; shift 2; mkdir -p "$O"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy OUT=$O mame/pred predtors -rompath ${ROMS:-roms} -video none -sound none -nothrottle -skip_gameinfo -seconds_to_run $S \
  -snapshot_directory "$O" -cfg_directory "$O/cfg" -nvram_directory "$O/nv" -autoboot_delay 0 -autoboot_script tools/mame_log.lua "$@" > "$O/mame.out" 2>&1
tail -3 "$O/mame.out"
