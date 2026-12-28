#!/bin/sh
cd "$(dirname "$0")/../.." && verilator --cc --exe --build -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint --top-module frame -Mdir sim/obj_position -o tb rtl/frame.sv sim/position/pos.cpp > /dev/null && sim/obj_position/tb
