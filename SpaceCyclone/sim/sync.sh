#!/bin/sh
# sync.sh: checks both sync pulses and the dots, see tb_sync.cpp
cd "$(dirname "$0")" || exit 1
mkdir -p obj_sync
verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --top-module video_timing -Mdir obj_sync -o tb -CFLAGS "-O3 -march=native" ../rtl/video_timing.sv tb_sync.cpp > obj_sync/log 2>&1 || { tail obj_sync/log; exit 1; }
obj_sync/tb
