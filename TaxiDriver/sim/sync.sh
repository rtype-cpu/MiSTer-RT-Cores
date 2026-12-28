#!/bin/bash
# sync.sh [pictures] [seed] [mean dots between changes]: sync pulses while H and V Position change, see sync_tb.cpp
cd "$(dirname "$0")" || exit 1
mkdir -p obj
verilator --cc --exe --build -j 1 -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --top-module video_timing -Mdir obj/sync -o sync_tb -CFLAGS -O3 \
	../rtl/video_timing.sv sync_tb.cpp > obj/sync.log 2>&1 || { cat obj/sync.log; exit 1; }
obj/sync/sync_tb ${1:-7000} ${2:-1} ${3:-30000}
