#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -j 1 -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint --top-module superwng_timing -Mdir obj_timing -o tb ../rtl/superwng_timing.sv tb_timing.cpp > obj_timing.log 2>&1 && obj_timing/tb
