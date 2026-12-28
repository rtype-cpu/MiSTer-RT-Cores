#!/bin/sh
# build.sh rom.bin mame|board short|full : needs Verilator 5 and GHDL 4. The result is sim/obj/tb_<timing>_<speed>
rom=$(realpath "$1"); T=$2; S=$3; M=0; [ "$T" = mame ] && M=1; [ "$T" = snap ] && M=1; H=0; [ "$S" = short ] && H=1; J=${J:-2}
cd "$(dirname "$0")" || exit 1
mkdir -p obj; [ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl; O=obj/${T:?}${S:?}; mkdir -p "$O"
X=.; BD=$R/arkanoid_board.sv; [ "$T" = snap ] && { python3 snap.py $R/arkanoid_board.sv ./tb.cpp obj/snapsrc || exit 1; X=obj/snapsrc; BD=$X/board.sv; }   # snap: see snap.py
make_tb() {   # compiler options
	verilator --savable --cc --exe --build -j $J -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
		--top-module top -GAS_MAME=$M -GSHORT=$H -Mdir "$O" -o tb -CFLAGS "-O3 -march=native -DAS_MAME=$M -DSHORT=$H $1" -LDFLAGS "-O3 $1" $X/tb.vlt top.sv \
		$BD $R/controls.sv $R/dial.sv $R/video.sv $R/ym2149.sv $R/m68705p.sv $R/dpram.sv $R/rom.sv fast.sv obj/cpu/T80pa.v $X/tb.cpp || exit 1
}
rm -rf "$O"; mkdir -p "$O"
make_tb "-fprofile-generate -fprofile-update=single"
"$O"/tb "$rom" 12 "$O"/run usejoy=1 || exit 1
rm -f "$O"/*.o "$O"/*.a "$O"/*.gch
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
mv -f "$O"/tb obj/tb_${T}_$S && echo built $T $S
