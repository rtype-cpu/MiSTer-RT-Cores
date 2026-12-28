#!/bin/sh
# Needs Verilator 5. build.sh [clocks per dot, 1 or 8]: the result is sim/obj<n>/tb
cd "$(dirname "$0")" || exit 1
M=${1:-1}
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 -GMULT=$M \
	--top-module board -Mdir obj$M -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=native -DMULT=$M" \
	-Wno-MULTIDRIVEN tb.vlt ../rtl/*.sv ../rtl/mc6809is.v ../rtl/jt49/*.v tb.cpp
