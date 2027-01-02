#!/bin/sh
cd "$(dirname "$0")" || exit 1
mkdir -p obj
time verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0 --top-module blitter -Mdir obj/replay -o tb_replay \
	-CFLAGS "-O3 -march=native" ../rtl/blitter.sv ../rtl/dpram.sv "$PWD/tb_replay.cpp"
