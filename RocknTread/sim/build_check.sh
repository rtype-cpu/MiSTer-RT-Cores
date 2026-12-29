#!/bin/bash
# The whole board as in build_full.sh, with memories as bad as they may be (make_check.py) and every word from the SDRAM compared with the ROM (check.sv).
# build_check.sh [rtl folder] [output folder]. Run obj_check/tb_full as in tb_full.cpp; INJECT=<byte address> spoils one bit there, to see that it is found.
cd "$(dirname "$0")"; O=${2:-obj_check}; python3 make_sim_cpu.py; python3 make_check.py $1; C=simcpu; K=chk
grep -q check $K/board_mem.sv || sed -i 's/^\tlogic dq; always_ff/\tcheck u_chk (.*);\n&/' $K/board_mem.sv
verilator --cc --exe --build -j 4 -O3 --no-assert --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN -Wno-INITIALDLY -Wno-UNOPTFLAT --Mdir $O --top-module board_mem full.vlt check.vlt $K/board_mem.sv check.sv mem_chip_fast.sv $K/{board,mem,video,short_line,crtc,tile_layer,sprite_line,ymz280b,ram16,sdram}.sv $C/{fx68k,uaddrPla,fx68kAlu}.sv tb_full.cpp -CFLAGS "-O3 -march=native -DCHECK" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1" -o tb_full
cp $C/*.mem .
