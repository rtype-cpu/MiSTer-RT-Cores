#!/bin/sh
# after build.sh: sim/obj_sync/sync_change and sim/obj_chk/checks
cd "$(dirname "$0")" || exit 1; [ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
V="verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert -Wno-MULTIDRIVEN"
$V -CFLAGS -O3 --top-module video_timing -Mdir obj_sync -o sync_change ../rtl/video_timing.sv sync_change.cpp && \
$V -CFLAGS "-O3 -march=native" -LDFLAGS -pthread --top-module top -Mdir obj_chk -o checks tb.vlt top.sv ../rtl/board.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/sound.sv ../rtl/controls.sv ../rtl/dpram.sv obj/cpu/T80pa.v checks.cpp
