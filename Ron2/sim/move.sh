#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -j 1 -O3 -Wno-fatal -Wno-lint --top-module ron2_timing -Mdir obj_move -o tb ../rtl/ron2_timing.sv tb_move.cpp > obj_move.log 2>&1 || { grep -i error obj_move.log; exit 1; }
for s in 1 2 3; do obj_move/tb 1000 $s; done
