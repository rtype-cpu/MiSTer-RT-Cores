#!/bin/bash
# usage: run_all.sh <rompath> <outdir> <kind> <inputs> [set ...]   hashes of every MAME picture
# MAME=<command> picks another MAME: use 0.270 or newer, older ones have the two interrupts swapped.
# With NEAR=1 or SPLIT=1 it looks for the pictures kept by run_games.sh instead.
R=$1; O=$2; K=$3; I=$4; shift 4; H=$(cd "$(dirname "$0")" && pwd)
for s in ${@:-equites equitess bullfgtr bullfgtrs kouyakyu gekisou}; do (
  d=$O/$s/$K; mkdir -p "$d"; cd "$d"; rm -rf p nv; mkfifo p; if [ -n "$SPLIT" ]; then python3 -I "$H/split_frames.py" miss < p > split.txt & elif [ -n "$NEAR" ]; then python3 -I "$H/near_frames.py" miss < p & else python3 -I "$H/hash_frames.py" < p > mame.txt & fi
  PIPE=$d/p LAST=${LAST:-2400} INPUTS="$I" SDL_VIDEODRIVER=dummy ${MAME:-mame} $s -rompath "$R" -video none -sound none -nothrottle -skip_gameinfo \
    -autoboot_delay 0 -autoboot_script "$H/cap_all.lua" -nvram_directory "$d/nv" -cfg_directory "$d/cfg" >/dev/null 2>&1; wait ) & done; wait
