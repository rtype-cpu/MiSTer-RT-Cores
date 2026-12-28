#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -j 1 -O3 -Wno-fatal -Wno-lint --top-module jantotsu_timing -Mdir obj_timing -o tb ../rtl/jantotsu_timing.sv tb_timing.cpp > obj_timing.log 2>&1 && obj_timing/tb
