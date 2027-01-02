#!/bin/bash
cd "$(dirname "$0")"
verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial 0 --noassert -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD -Wno-REALCVT -Wno-UNOPTFLAT -Wno-MULTIDRIVEN \
  --Mdir obj_sound --top-module sound_board ../rtl/{sound_board,analog,msm5232,i8085,i8155}.sv ../rtl/jt49/*.v tb_sound.cpp -CFLAGS "-O3 -march=native" -o tb_sound
