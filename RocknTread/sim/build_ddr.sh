#!/bin/bash
cd "$(dirname "$0")"; verilator --cc --exe --build -j 4 -O3 --x-assign 0 -Wno-lint -Wno-style -Wno-fatal --Mdir obj_ddr --top-module ddr_share ../rtl/ddr_share.sv tb_ddr.cpp -CFLAGS -O2 -o tb_ddr
