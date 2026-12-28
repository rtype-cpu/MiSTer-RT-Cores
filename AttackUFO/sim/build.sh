#!/bin/sh
# Needs Verilator 5. Results: sim/obj5/tb (5 clocks per dot, faster) and sim/obj8/tb (8, as in the core)
cd "$(dirname "$0")" || exit 1
for n in 5 8; do
verilator --cc --exe --build -j 2 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --noassert --top-module attackufo_board -GDOT_LAST=$((n-1)) -Mdir obj$n -o tb \
  -CFLAGS "-O3 -march=native -std=c++20 -DDOT=$n" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2" tb.vlt ../rtl/attackufo_board.sv ../rtl/vic6560.sv ../rtl/cpu6502.sv ../rtl/dpram.sv "$PWD/tb.cpp" &
done; wait
