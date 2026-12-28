#!/bin/bash
# in the simulation container
cd /w/sim/cpu; mkdir -p obj; cp /w/core/rtl/ucode8088.hex .
verilator --cc --exe --build -j 3 -O3 --public-flat-rw -Wno-fatal -Wno-lint --top-module cpu8088 -Mdir obj -o tb -CFLAGS "-O2 -std=c++17" ../../core/rtl/cpu8088.sv ../../core/rtl/alu8088.sv tb.cpp > obj.log 2>&1 || { grep -E "Error|error" obj.log | head -20; exit 1; }
