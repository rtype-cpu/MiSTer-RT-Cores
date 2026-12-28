#!/bin/sh
# build.sh rom.bin [bench.cpp name] : needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# Built twice: the first program is run for some frames to see what matters for speed.
rom=$(realpath "$1"); BENCH=${2:-tb.cpp}; cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
sed 's/^module jtopl(/module jtopl_core(/' $R/jtopl/jtopl.v > obj/jtopl_core.v
make_tb() {
	rm -f obj/*.o obj/*.a
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
		--top-module top -Mdir obj -o ${BENCH%.cpp} -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv \
		$R/board.sv $R/blitter.sv $R/sdram.sv $R/controls.sv $R/marker.sv $R/video_timing.sv $R/dpram.sv \
		obj/jtopl_core.v $R/jtopl/jtopl_*.v fast.sv obj/cpu/T80pa.v $BENCH || exit 1
}
rm -f obj/*.gcda
make_tb "-fprofile-generate -fprofile-update=single"
obj/${BENCH%.cpp} "$rom" 40 obj/prof || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
