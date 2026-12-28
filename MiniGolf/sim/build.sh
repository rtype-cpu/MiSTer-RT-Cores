#!/bin/sh
# Needs Verilator 5. obj_ext: interrupts as in MAME 0.276; obj_board: the board; obj_full: with coin switches, dial and
# plunger controls. 3 clocks per dot. obj_*_fast: no picture from the beam, 8 times as fast
cd "$(dirname "$0")" || exit 1
one() { n=$1; top=$2; src=$3; shift 3; verilator --cc --exe --build -j 1 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --noassert --top-module $top "$@" -Mdir obj_$n -o tb \
  -CFLAGS "-O3 -march=x86-64-v2 -std=c++20" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2" tb.vlt ../rtl/minigolf_game.sv ../rtl/minigolf_sound.sv ../rtl/coin_pulse.sv ../rtl/dial_control.sv ../rtl/minigolf_board.sv ../rtl/cpu6502.sv ../rtl/dpram.sv "$PWD/$src" > obj_$n.log 2>&1 || { grep -A5 -i error obj_$n.log | head -40; exit 1; }; }
one ext minigolf_board tb.cpp -GLIKE_MAME=1 -GDOT_LAST=2 -GEXT=1 "-CFLAGS" "-DEXT=1" &
one ext_fast minigolf_board tb.cpp -GLIKE_MAME=1 -GDOT_LAST=2 -GEXT=1 -GFAST=1 "-CFLAGS" "-DEXT=1 -DFAST=1" &
wait
one board minigolf_board tb.cpp -GLIKE_MAME=1 -GDOT_LAST=2 -GEXT=0 &
one board_fast minigolf_board tb.cpp -GLIKE_MAME=1 -GDOT_LAST=2 -GEXT=0 -GFAST=1 "-CFLAGS" "-DFAST=1" &
[ -f tb_full.cpp ] && one full minigolf_game tb_full.cpp -GDOT_LAST=2 -GMS=18144 &
[ -f tb_full.cpp ] && one real minigolf_game tb_full.cpp -GDOT_LAST=7 -GMS=48384 -CFLAGS -DREAL &
wait; grep -h "%Warning" obj_*.log | sort | uniq -c | sort -rn | head -${1:-12}
