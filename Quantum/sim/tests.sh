#!/bin/sh
# tests.sh: builds pause (fast), pausef (all clocks) and position (positionq: without the picture memories); Verilator 5
cd "$(dirname "$0")" || exit 1
cp ../rtl/fx68k/*.mem .
W="-Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert"
SRC="../rtl/fx68k/fx68k.sv ../rtl/fx68k/fx68kAlu.sv ../rtl/fx68k/uaddrPla.sv ../rtl/dpram.sv ../rtl/avg.sv ../rtl/picture.sv ../rtl/pokey.sv ../rtl/nvram.sv ../rtl/board.sv ../rtl/controls.sv game.sv tb.vlt pause.cpp"
verilator --cc --exe --build -j 5 -O3 $W -GFAST=1 --top-module game -Mdir obj_pause -o pause -CFLAGS "-O3 -march=native -DFAST=1" -MAKEFLAGS OPT_FAST=-O3 $SRC 2>&1 | grep -E "rror"
verilator --cc --exe --build -j 5 -O3 $W -GFAST=0 --top-module game -Mdir obj_pausef -o pause -CFLAGS "-O3 -march=native -DFAST=0" -MAKEFLAGS OPT_FAST=-O3 $SRC 2>&1 | grep -E "rror"
verilator --cc --exe --build -j 5 -O3 $W --top-module picture -Mdir obj_position -o position -CFLAGS "-O3 -march=native" ../rtl/picture.sv ../rtl/dpram.sv position.cpp 2>&1 | grep -E "rror"
verilator --cc --exe --build -j 5 -O3 $W -GFAST=1 --top-module picture -Mdir obj_positionq -o position -CFLAGS "-O3 -march=native" ../rtl/picture.sv ../rtl/dpram.sv position.cpp 2>&1 | grep -E "rror"
ls -la obj_positionq/position obj_pause/pause obj_pausef/pause obj_position/position
