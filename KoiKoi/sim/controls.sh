#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -j 2 -Wno-fatal -Wno-lint --x-initial 0 -GMS=4 --top-module controls -Mdir obj_controls -o tb ../rtl/controls.sv tb_controls.cpp > obj_controls.log 2>&1 && obj_controls/tb
