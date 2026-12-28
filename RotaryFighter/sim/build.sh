#!/bin/bash
# in the tool container, from the project folder: sim/obj/tb
export HOME=/tmp CCACHE_DISABLE=1; mkdir -p sim
verilator --cc --exe --build -j 2 -O3 --x-assign fast --x-initial fast --noassert -Wno-fatal -Wno-WIDTH -DSIM --top-module board --Mdir sim/${OBJ:-obj2} -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -CFLAGS "-march=native -O3" core/rtl/i808x.sv core/rtl/sound.sv core/rtl/shorter.sv core/rtl/board.sv sim/tb.cpp -o tb > sim/obj.log 2>&1 || { grep -A6 -E '%Error|error:' sim/obj.log | head -60; exit 1; }
echo built
