#!/bin/sh
# build.sh rom.bin mame|board : needs Verilator 5 and GHDL 4. The result is sim/obj_<kind>/tb
# mame: 60.00 Hz and MAME's priority rule, to compare number by number. board: the core as it is.
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
P="-GHT=384 -GVT=263 -GMP=0"; D="-DHT=384 -DVT=263"; [ $2 = mame ] && { P="-GHT=400 -GVT=250 -GMP=1"; D="-DHT=400 -DVT=250"; }
[ -n "$NOFM" ] && P="$P -DNOFM"
sed 's/^module jtopl(/module jtopl_core(/' $R/jtopl/jtopl.v > obj/jtopl_core.v
# Built twice: the first program (its own folder) is run for some frames to see what matters for speed.
make_tb() {
	mkdir -p $1
	verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
		--top-module top $P -Mdir $1 -o tb -CFLAGS "-O3 -march=native $D $2" -LDFLAGS "$2" tb.vlt top.sv \
		$R/mightguy_board.sv $R/sound.sv $R/nb1412m2.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv \
		obj/jtopl_core.v $R/jtopl/jtopl_*.v fast.sv obj/cpu/T80pa.v tb.cpp || exit 1
}
O=obj_$2${NOFM:+_nofm}$TAG
make_tb ${O}_gen "-fprofile-generate -fprofile-update=single"
${O}_gen/tb "$rom" 30 ${O}_gen/prof || exit 1
mkdir -p $O; cp ${O}_gen/*.gcda $O/
make_tb $O "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
