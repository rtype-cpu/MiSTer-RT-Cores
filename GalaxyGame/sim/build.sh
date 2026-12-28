#!/bin/bash
cd "$(dirname "$0")"
one() { verilator --cc --exe --build -j 2 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --top-module tb_top tb.vlt tb_top.sv -Mdir obj_$1 -o tb -CFLAGS "-O3 -march=native -std=c++20" tb_top.sv ../rtl/board.sv ../rtl/pdp11.sv ../rtl/ke11.sv ../rtl/screen.sv ../rtl/controls.sv $PWD/tb.cpp > obj_$1.log 2>&1 || { grep -E "Error|error" obj_$1.log | head -20; exit 1; }; }
one all; grep -hE "Warning-(WIDTHT|LATCH|MULTI|UNDRIVEN|PIN|IMPL|CASE)" obj_all.log | sort | uniq | head -20; ls obj_*/tb
