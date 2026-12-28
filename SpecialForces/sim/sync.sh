#!/bin/sh
cd "$(dirname "$0")"; mkdir -p obj; verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --top-module video_timing -Mdir obj/sync -o tb ../rtl/video_timing.sv tb_sync.cpp > obj/sync.log 2>&1 || { tail obj/sync.log; exit 1; }; obj/sync/tb
