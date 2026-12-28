#!/bin/sh
cd "$(dirname "$0")" || exit 1; mkdir -p obj
verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint --top-module video_timing -Mdir obj/pos -o pos -CFLAGS -O2 ../rtl/video_timing.sv pos.cpp > obj/pos.log 2>&1 && obj/pos/pos
