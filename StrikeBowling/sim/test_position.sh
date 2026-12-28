#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --top-module video_timing -Mdir obj_position -o test \
	../rtl/video_timing.sv "$PWD/test_position.cpp" > obj_position.log 2>&1 || { cat obj_position.log; exit 1; }
obj_position/test
