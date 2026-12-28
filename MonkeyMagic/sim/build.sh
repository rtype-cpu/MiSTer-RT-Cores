#!/bin/bash
# in the tool container, from the project folder: sim/obj_full/tb and sim/obj_fast/tb (4 clocks a dot)
export HOME=/tmp CCACHE_DISABLE=1
b() { verilator --cc --exe --build -j 1 -O3 --x-assign fast --x-initial fast --noassert -Wno-fatal -Wno-WIDTH -DSIM $2 --top-module mmagic --Mdir sim/obj_$1 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -CFLAGS "-march=native $2" core/rtl/mmagic.sv core/rtl/i8085.sv core/rtl/sound.sv sim/tb.cpp -o tb > sim/obj_$1.log 2>&1 || grep -A5 -i error sim/obj_$1.log; }
mkdir -p sim; b full "" & b fast -DSIM_FAST & wait
