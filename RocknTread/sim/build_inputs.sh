#!/bin/bash
# Controller and keyboard to the board's input registers. Run obj_inputs/tb_inputs from this folder.
cd "$(dirname "$0")"; C=simcpu; python3 make_sim_cpu.py
verilator --cc --exe --build -j 4 -O3 --no-assert --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN -Wno-INITIALDLY -Wno-UNOPTFLAT --Mdir obj_inputs --top-module inputs_top inputs_top.sv ../rtl/{controls,board,video,short_line,crtc,tile_layer,sprite_line,ymz280b,ram16}.sv $C/{fx68k,uaddrPla,fx68kAlu}.sv tb_inputs.cpp -CFLAGS -O2 -o tb_inputs
cp $C/*.mem .
