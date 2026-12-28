#!/bin/sh
# where the time of the simulation goes. prof.sh <rom image> <game>
cd "$(dirname "$0")" || exit 1; rm -rf obj_pg; mkdir obj_pg
verilator --cc --exe --build -j 4 -O3 --prof-cfuncs -MAKEFLAGS OPT_FAST=-O2 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --noassert --top-module top -Mdir obj_pg -o tb -CFLAGS "-O2 -pg" -LDFLAGS "-pg" \
 tb.vlt top.sv ../rtl/controls.sv ../rtl/board.sv ../rtl/timing.sv ../rtl/video.sv ../rtl/questions.sv ../rtl/sound.sv ../rtl/ay8910.sv ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp > obj_pg/log 2>&1
cd obj_pg; ./tb "$1" 30 x game=$2 as=1; gprof ./tb gmon.out 2>/dev/null | head -40 | cut -c1-170
