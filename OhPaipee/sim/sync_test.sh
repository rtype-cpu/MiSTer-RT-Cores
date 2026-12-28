#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -Wno-fatal -Mdir obj_sync -o t ../rtl/video_timing.sv ../rtl/shorter.sv --top-module video_timing sync_test.cpp > /dev/null && obj_sync/t
