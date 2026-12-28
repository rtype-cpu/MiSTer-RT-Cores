#!/bin/bash
cd /w/sim/sync; R=${RTL:-../../core/rtl}
for t in tb change; do O=obj_$t; mkdir -p $O; verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint --top-module top -Mdir $O -o tb -CFLAGS "-O3 -std=c++17" top.sv $R/video.sv ../../core/rtl/ram.sv $t.cpp > $O.log 2>&1 || { grep -E "Error|error" $O.log | head; exit 1; }; done
