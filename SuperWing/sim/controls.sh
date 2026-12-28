#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -j 1 -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint --top-module controls -Mdir obj_controls -o tb ../rtl/controls.sv tb_controls.cpp > obj_controls.log 2>&1 && obj_controls/tb "$@"
