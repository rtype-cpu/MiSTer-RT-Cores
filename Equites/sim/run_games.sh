#!/bin/bash
# usage: run_games.sh <tb> <outdir> <kind> <pictures> <inputs> set:mod:in1 ...   hashes of every picture of the whole board
T=$(realpath "$1"); O=$2; K=$3; N=$4; I=$5; shift 5; cd "$(dirname "$0")"
for a in "$@"; do IFS=: read s m i <<< "$a"; (
  d=$O/$s/$K; mkdir -p "$d"; rm -f "$d/pics.rgb"; mkfifo "$d/pics.rgb"; python3 -I "$PWD/game_hash.py" "$d/pics.rgb" "$d/mame.txt" "$d/miss" > "$d/core.txt" &
  "$T" roms/$s.bin "$d" $N mod=$m in1=$i all=1 in="$I" > "$d/log" 2>&1; wait ) & done; wait
