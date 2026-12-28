#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
D=${OBJ:-obj}; mkdir -p $D
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
P=$PWD/$D/prof
make_tb() {
rm -f $D/*.o $D/*.gch $D/*.a $D/tb
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module top -Mdir $D -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=${ARCH:-native} $1" -LDFLAGS "$1" -Wno-MULTIDRIVEN \
	tb.vlt top.sv ../rtl/board.sv ../rtl/video.sv ../rtl/frame.sv ../rtl/sound.sv ../rtl/controls.sv ../rtl/dpram.sv obj/cpu/T80pa.v ${TB:-tb.cpp}
}
[ -z "$1" ] && { make_tb ""; exit; }     # with a ROM image: built twice, the second time with the profile of a short run
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && (cd .. && sim/$D/tb "$1" ${RUN:-6 "$P/x" wav=1 rgb=1}) && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
