#!/bin/bash
cd "$(dirname "$0")"; verilator -Wno-fatal --cc --exe --build -O3 --x-initial 0 -CFLAGS -O3 --top-module fi_video --Mdir obj_pos -o pos ../rtl/fi_video.sv pos_tb.cpp > obj_pos.log 2>&1 || { grep -E "%Error|error:" obj_pos.log | head; exit 1; }
