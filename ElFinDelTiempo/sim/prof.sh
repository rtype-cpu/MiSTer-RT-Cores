#!/bin/sh
# where the time of the simulation goes. prof.sh <rom image>
cd "$(dirname "$0")" || exit 1; rm -rf obj_pg; mkdir obj_pg
verilator --cc --exe --build -j 4 -O3 --prof-cfuncs -MAKEFLAGS OPT_FAST=-O2 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --noassert --top-module board -Mdir obj_pg -o tb -CFLAGS "-O2 -pg" -LDFLAGS "-pg" \
 tb.vlt ../rtl/board.sv ../rtl/timing.sv ../rtl/video.sv ../rtl/background.sv ../rtl/colours.sv ../rtl/sound.sv ../rtl/cpu6802.sv ../rtl/ay8910.sv ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp > obj_pg/log 2>&1
cd obj_pg; ./tb "$1" 40 x as=1; gprof ./tb gmon.out 2>/dev/null | head -40 | cut -c1-150
