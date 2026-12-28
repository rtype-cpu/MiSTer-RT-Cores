#!/bin/bash
cd /w/sim/video; mkdir -p obj
verilator --cc --exe --build -j 3 -O3 --public-flat-rw -Wno-fatal -Wno-lint --top-module top -Mdir obj -o tb -CFLAGS "-O2 -std=c++17" top.sv ../sdram_model.sv ../../core/rtl/{ram,sdram,video}.sv tb.cpp > obj.log 2>&1 || { grep -E "Error|error" obj.log | head -20; exit 1; }
