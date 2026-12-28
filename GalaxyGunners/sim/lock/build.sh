#!/bin/bash
cd /w/sim/lock; mkdir -p obj; cp /w/core/rtl/ucode8088.hex .
verilator --cc --exe --build -j 3 -O3 --x-assign fast --x-initial fast pub.vlt -Wno-fatal -Wno-lint --top-module cpu8088 -Mdir obj -o tb -CFLAGS "-O3 -march=native -std=c++17" ../../core/rtl/{cpu8088,alu8088}.sv tb.cpp > obj.log 2>&1 || { grep -E "Error|error" obj.log | head -20; exit 1; }
