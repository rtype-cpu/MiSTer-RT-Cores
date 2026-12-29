#!/bin/sh
# Needs Verilator 5. obj_mame/tb: the board with the picture timing of MAME; obj_board/tb: with its own;
# obj_game/tb: with the controls and the coin switches; obj_robust/tb: pauses and picture positions. All with 2 clocks per dot;
# obj_game8 and obj_robust8: with 8, as in the core, for the shorter picture
cd "$(dirname "$0")" || exit 1
one() { n=$1; top=$2; src=$3; shift 3; verilator --cc --exe --build -j 1 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --noassert --top-module $top -GDOT_LAST=$((${D:-2}-1)) "$@" -Mdir obj_$n -o tb \
  -CFLAGS "-O3 -march=native -std=c++20 -DDOT=${D:-2}" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2" tb.vlt ../rtl/cocoloco_game.sv ../rtl/coin_pulse.sv ../rtl/cocoloco_board.sv ../rtl/ay8910.sv ../rtl/cpu6502.sv ../rtl/dpram.sv "$PWD/$src" > obj_$n.log 2>&1 || { tail -30 obj_$n.log; exit 1; }; }
one mame cocoloco_board tb.cpp -GH_LAST=383 -GV_LAST=261 & one board cocoloco_board tb.cpp & one game cocoloco_game tb_game.cpp -GMS=10000 & one robust cocoloco_game tb_robust.cpp -GMS=10000 & wait
D=8; one game8 cocoloco_game tb_game.cpp -GMS=40000 & one robust8 cocoloco_game tb_robust.cpp -GMS=40000 & wait; ls -la obj_*/tb
