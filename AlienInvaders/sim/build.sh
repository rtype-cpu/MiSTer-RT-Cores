#!/bin/sh
# build.sh mame builds only the first two
# Needs Verilator 5. obj_mame/tb: timing of MAME; obj_count/tb: the same with the cycle counter; obj_real/tb: that of the core; obj_hw/tb: the same with the core's 48 MHz
cd "$(dirname "$0")" || exit 1
one() { n=$1; shift; verilator --cc --exe --build -j 1 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --noassert --top-module alinvade_board "$@" -Mdir obj_$n -o tb \
  -CFLAGS "-O3 -march=native -std=c++20" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2" tb.vlt ${BOARD:-../rtl/alinvade_board.sv} ../rtl/cpu6502.sv ../rtl/dpram.sv "$PWD/tb.cpp" > obj_$n.log 2>&1 || { tail -30 obj_$n.log; exit 1; }; }
[ "$1" = old ] && { BOARD=../../old/alinvade_board.sv; one oldreal -GK=1 -CFLAGS -DREAL & one oldhw -GK=4 -CFLAGS "-DREAL -DK=4" & wait; exit; }   # another board file, to see a test fail
[ -n "$1" ] && { one mame -GK=1 -GMAME=1 & one count -GK=1 -GMAME=2 & wait; exit; }
one mame -GK=1 -GMAME=1 & one count -GK=1 -GMAME=2 & wait; one real -GK=1 -CFLAGS -DREAL & one hw -GK=4 -CFLAGS "-DREAL -DK=4" & wait; grep -h '%Warning' obj_*.log | sort | uniq -c; ls -la obj_*/tb
