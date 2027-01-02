#!/bin/bash
# Measures the sync outputs: loading, play, reset, and changes of the picture position.   usage: build_sync.sh [video.sv]
cd "$(dirname "$0")"; C=simcpu; python3 make_sim_cpu.py; N=obj_sync; [ -n "$1" ] && N=obj_sync2
verilator --cc --exe --build -j 2 -O3 --x-assign fast --x-initial 0 --noassert -DSIM_NO_SOUND -Wno-lint -Wno-style -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN -Wno-INITIALDLY -Wno-UNOPTFLAT -Wno-REALCVT \
  --Mdir $N --top-module equites_board ${1:-../rtl/video.sv} ../rtl/{equites_board,sound_board,analog,msm5232,i8085,i8155,alpha8201,hmcs40,dpram}.sv ../rtl/jt49/*.v $C/{fx68k,uaddrPla,fx68kAlu}.sv tb_sync.cpp -CFLAGS "-O3 -march=native" -o tb
cp $C/*.mem .
