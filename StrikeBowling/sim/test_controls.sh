#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --top-module controls -Mdir obj_controls -o test \
	../rtl/controls.sv "$PWD/test_controls.cpp" > obj_controls.log 2>&1 || { cat obj_controls.log; exit 1; }
obj_controls/test
