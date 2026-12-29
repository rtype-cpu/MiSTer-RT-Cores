#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj_tb/tb, made twice: the second time with the profile of a short run
# build.sh <rom image>     then sim/obj_fast/tb is the same without the picture (pix=0) and with fewer clocks for a dot
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
P=$PWD/obj_prof
J=../rtl/jt49
D=obj_tb; X=
make_tb() {
	rm -f $D/*.o $D/*.gch $D/*.a $D/tb
	verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert \
	--top-module ssingles_board -Mdir $D $X -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	tb.vlt ../rtl/ssingles_board.sv ../rtl/ssingles_timing.sv ../rtl/ssingles_video.sv ../rtl/ssingles_frames.sv ../rtl/speech.sv ../rtl/dpram.sv \
	$J/jt49.v $J/jt49_bus.v $J/jt49_div.v $J/jt49_eg.v $J/jt49_exp.v $J/jt49_noise.v $J/jt49_cen.v obj/cpu/T80pa.v tb.cpp
}
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $D/tb "$1" 60 "$P/x" as=1 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
ls -la obj_tb/tb
D=obj_fast; X="-GDOT=2 +define+NO_VIDEO"
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $D/tb "$1" 60 "$P/x" as=1 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
ls -la obj_tb/tb obj_fast/tb
