#!/bin/bash
# The whole board with the real memory side, see tb_full.cpp. As for build_board.sh, run it from a folder with the two .mem files.
# "build_full.sh fast" takes the chip model without the pins' tri-state stage (same data times, same output, quicker), as obj_fast.
cd "$(dirname "$0")"; C=simcpu; python3 make_sim_cpu.py; M=mem_chip.sv; O=obj_full; [ "$1" = fast ] && M=mem_chip_fast.sv O=obj_fast
verilator --cc --exe --build -j 4 -O3 --no-assert --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN -Wno-INITIALDLY -Wno-UNOPTFLAT --Mdir $O --top-module board_mem full.vlt board_mem.sv $M ../rtl/{board,mem,video,short_line,crtc,tile_layer,sprite_line,ymz280b,ram16}.sv ../rtl/sdram/sdram.sv $C/{fx68k,uaddrPla,fx68kAlu}.sv tb_full.cpp -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1" -o tb_full
cp $C/*.mem .
