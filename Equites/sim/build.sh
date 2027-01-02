#!/bin/bash
# The whole board; "build.sh nosound" leaves the sound board out and is faster.
# "build.sh mametime" also gives the picture MAME's timing, to compare whole games.
# "build.sh mamedraw" draws the whole picture from the memory at its end, as MAME does.
# "build.sh mamesound" is mametime with the sound board, to compare every write.
# Run the result from this folder: the processor reads its two .mem files here.
cd "$(dirname "$0")"; C=simcpu; python3 make_sim_cpu.py; N=obj; D=; [ "$1" = nosound ] && N=obj_ns && D=-DSIM_NO_SOUND; [ "$1" = mametime ] && N=obj_mt && D="-DSIM_NO_SOUND -DSIM_MAME_TIMING"; [ "$1" = mamedraw ] && N=obj_md && D="-DSIM_NO_SOUND -DSIM_MAME_TIMING -DSIM_MAME_DRAW"
[ "$1" = mamesound ] && N=obj_ms && D="-DSIM_MAME_TIMING"
verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial 0 --noassert $D -Wno-lint -Wno-style -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN -Wno-INITIALDLY -Wno-UNOPTFLAT -Wno-REALCVT \
  --Mdir $N --top-module equites_board ../rtl/{equites_board,video,sound_board,analog,msm5232,i8085,i8155,alpha8201,hmcs40,dpram}.sv ../rtl/jt49/*.v $C/{fx68k,uaddrPla,fx68kAlu}.sv tb.cpp -CFLAGS "-O3 -march=native" -o tb
cp $C/*.mem .
