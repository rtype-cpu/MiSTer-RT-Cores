#!/bin/bash
# The whole board. No assertions: the 68000's ALU has a unique case without an entry for the idle state before the first instruction. The simulator must be run from a folder that holds the two .mem files (this one).
cd "$(dirname "$0")"; C=simcpu; python3 make_sim_cpu.py
verilator --cc --exe --build -j 4 -O3 --no-assert --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN -Wno-INITIALDLY -Wno-UNOPTFLAT --Mdir obj_board --top-module board ../rtl/{board,video,short_line,crtc,tile_layer,sprite_line,ymz280b,ram16}.sv $C/{fx68k,uaddrPla,fx68kAlu}.sv tb_board.cpp -CFLAGS -O2 -o tb_board
cp $C/*.mem .
