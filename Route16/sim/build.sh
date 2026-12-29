#!/bin/sh
# build.sh [clocks for a dot: 8 or 4] [rom image]   Needs Verilator 5 and GHDL 4. The result is sim/obj<n>/tb
# With a ROM image it is built twice, the second time with the profile of a short run (faster).
cd "$(dirname "$0")" || exit 1
D=${1:-8}
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
P=$PWD/obj$D/prof
make_tb() {
	rm -f obj$D/*.o obj$D/*.gch obj$D/*.a obj$D/tb
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal --x-initial 0 -DDIV=$D -DCPU_CLOCK \
	--top-module top -Mdir obj$D -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=native -DDIV=$D $1" -LDFLAGS "-lm $1" \
	tb.vlt top.sv ../rtl/board.sv ../rtl/video.sv ../rtl/shorter.sv ../rtl/ay8910.sv ../rtl/sn76477.sv ../rtl/sound.sv ../rtl/controls.sv ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp
}
rm -rf obj$D; mkdir -p "$P/x"
[ -z "$2" ] && { make_tb ""; exit; }
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && (cd "$P" && ../tb "$2" 12 "$P/x" mame=1) && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
