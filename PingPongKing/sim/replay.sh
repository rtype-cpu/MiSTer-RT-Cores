#!/bin/sh
# replay.sh mame|board : builds obj/replay_mame or obj/replay_board
cd "$(dirname "$0")" || exit 1; M=0; [ "$1" = mame ] && M=1; R=../rtl; mkdir -p obj
rm -f obj/rp$1/tb obj/replay_$1; verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS "OPT_FAST=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing --top-module top -GAS_MAME=$M -Mdir obj/rp$1 -o tb -CFLAGS "-O3 -march=native" \
	tb.vlt replay.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv replay.cpp > obj/replay_$1.log 2>&1; cp obj/rp$1/tb obj/replay_$1 && echo built replay $1
