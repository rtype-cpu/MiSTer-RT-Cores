#!/bin/sh
# prof.sh : where the simulator spends its time
cd "$(dirname "$0")"; R=../rtl; rm -rf objp; mkdir objp; cp obj/ay_core.sv objp/
verilator --cc --exe --build -j 4 -O3  -MAKEFLAGS "OPT_FAST=-O2" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing --top-module top -Mdir objp -o tb -CFLAGS "-O2 -pg -march=native" -LDFLAGS "-pg" tb.vlt top.sv $R/commsega_board.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv objp/ay_core.sv obj/cpu/T80pa.v tb.cpp > objp.log 2>&1; tail -5 objp.log
cd objp; ./tb ../../../roms/rom.bin 10 /tmp/x as=1; gprof ./tb gmon.out | head -40 | cut -c1-170
