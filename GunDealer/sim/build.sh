#!/bin/sh
# build.sh rom.bin mame|board short|full : needs Verilator 5 and GHDL 4. The result is sim/obj/tb_<timing>_<speed>
rom=$(realpath "$1"); T=$2; S=$3; M=0; [ "$T" = mame ] && M=1; H=0; [ "$S" = short ] && H=1; J=${J:-2}
cd "$(dirname "$0")" || exit 1
mkdir -p obj; [ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
r=$(sed -n 's/^  assign r = \(n[0-9]*_q\);.*/\1/p' obj/cpu/T80pa.v); sed "s/\b${r:?}\b/r_refresh/g" obj/cpu/T80pa.v > obj/cpu/T80.v    # a name for the refresh counter
V=../rtl/video.sv; [ $H = 1 ] && V=short.sv
R=../rtl; sed "s/^module jt03(/module jt03_core(/; s/^module jt03 /module jt03_core /" $R/jt12/jt03.v > obj/jt03_core.v; N=${T:?}${S:?}
make_tb() {   # directory, compiler options
	mkdir -p "$1"
	verilator --cc --exe --build -j $J -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
		--top-module top -GAS_MAME=$M -GSHORT=$H -Mdir "$1" -o tb -CFLAGS "-O3 -DAS_MAME=$M -DSHORT=$H $2" -LDFLAGS "-O3 $2" tb.vlt top.sv \
		$R/gundealr_board.sv $R/controls.sv $V $R/video_timing.sv $R/dpram.sv $R/rom.sv obj/jt03_core.v $R/jt12/jt03_acc.v $R/jt12/jt12_*.v $R/jt49/*.v fast.sv obj/cpu/T80.v tb.cpp || exit 1
}
O=obj/$N; mkdir -p "$O"
rm -f "${O:?}"/*.gcda "${O:?}"/*.o "${O:?}"/*.a
make_tb "$O" "-fprofile-generate -fprofile-update=single"
"$O"/tb "$rom" 12 "$O"/run || exit 1
rm -f "${O:?}"/*.o "${O:?}"/*.a "${O:?}"/*.gch
make_tb "$O" "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
cp "$O"/tb "$O"/tb.new && mv "$O"/tb.new obj/tb_${T}_$S && echo built $T $S
