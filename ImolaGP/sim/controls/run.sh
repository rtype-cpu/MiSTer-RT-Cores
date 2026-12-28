#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint --top-module controls -GMS=480 -Mdir ../obj_controls -o tb ../../rtl/controls.sv ctl.cpp > /dev/null && ../obj_controls/tb
