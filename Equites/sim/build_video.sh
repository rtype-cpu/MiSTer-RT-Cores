#!/bin/bash
cd "$(dirname "$0")"
verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial 0 --noassert -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN \
  --Mdir obj_video --top-module video ../rtl/video.sv tb_video.cpp -CFLAGS "-O3 -march=native" -o tb_video
