#!/bin/sh
# build.sh <rom image>: needs Verilator 5 and GHDL 4. The result is sim/obj_tb/tb, made twice: the second time with the profile of a short run
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
D=${D:-obj_tb}; P=$PWD/obj_prof_$D
make_tb() {
	rm -f $D/*.o $D/*.gch $D/*.a $D/tb
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert \
	--top-module top -Mdir $D -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	tb.vlt top.sv ../rtl/trivia_board.sv ../rtl/trivia_sound.sv ../rtl/nb8202.sv ../rtl/controls.sv ../rtl/dpram.sv ../rtl/dpram2.sv obj/cpu/T80pa.v tb.cpp
}
rm -rf "$P"; mkdir -p "$P/x"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $D/tb "$1" 60 "$P/x" mame=1 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
