#!/bin/sh
# build.sh rom.bin : needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# Built twice: the first program is run for some frames to see what matters for speed.
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
[ obj/cpu/T80pa.v -nt ../rtl/T80/T80.vhd ] || ./make_cpu.sh || exit 1
R=../rtl
sed 's/^module jt49 (/module jt49_core (/' $R/jt49/jt49.v > obj/jt49_core.v
make_tb() {
	rm -f obj/*.o obj/*.a
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
		--top-module top -Mdir obj -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv \
		$R/skyarmy_board.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv \
		obj/jt49_core.v $R/jt49/jt49_*.v fast.sv obj/cpu/T80pa.v tb.cpp || exit 1
}
rm -f obj/*.gcda
make_tb "-fprofile-generate -fprofile-update=single"
obj/tb "$rom" 20 obj/prof || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
