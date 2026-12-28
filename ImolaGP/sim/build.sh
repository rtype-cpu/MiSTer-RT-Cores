#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb. build.sh <rom image>: built twice, the second time with a profile
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
P=$PWD/obj/prof
# clocks that work on both edges: half the evaluations
rm -rf obj/src; mkdir -p obj/src
for f in top.sv ../rtl/*.sv ../rtl/jt49/*.v obj/cpu/T80pa.v; do sed -E 's/posedge (\w*clk|CLK|clk_n)\b/edge \1/g' "$f" > obj/src/$(basename "$f"); done
make_tb() {
rm -f obj/*.o obj/*.gch obj/*.a obj/tb
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module top -Mdir obj -o tb --x-assign fast --noassert --threads 1 -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" -Wno-MULTIDRIVEN \
	tb.vlt obj/src/*.sv obj/src/*.v tb.cpp
}
[ -z "$1" ] && { make_tb ""; exit; }
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && (cd .. && sim/obj/tb "$1" 15 "$P/x" rec=1 mame=1) && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
