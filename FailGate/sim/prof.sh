#!/bin/sh
# prof.sh rom.bin : where the simulation spends its time
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
R=../rtl; O=obj_prof; mkdir -p $O; sed 's/^module jt51(/module jt51_core(/' $R/jt51/jt51.v > $O/jt51_core.v
verilator --cc --exe --build -j 3 -O3 --prof-cfuncs --stats -MAKEFLAGS "OPT_FAST=-O2 OPT_SLOW=-O1 OPT_GLOBAL=-O2" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --top-module top -Mdir $O -o tb -CFLAGS "-pg" -LDFLAGS "-pg" tb.vlt top.sv sdram_model.sv $R/failgate.sv $R/sound.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/ram.sv $R/loader.sv $R/sdram.sv $O/jt51_core.v $R/jt51/jt51_*.v fast.sv obj/cpu/T80pa.v tb.cpp -CFLAGS "-DVL_NO_X" > $O/log.txt 2>&1 || exit 1
cd $O; ./tb "$rom" 60 p secs=20; gprof ./tb gmon.out 2>/dev/null > ../prof.txt; head -30 ../prof.txt | cut -c1-150
