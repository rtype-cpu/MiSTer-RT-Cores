#!/bin/sh
# build.sh name [verilator -G options] : needs Verilator 5 and GHDL 4. The result is sim/obj/name/tb
# name mame: MAME timing, 4 clocks per processor clock. name real: the core as it is on the FPGA.
n=$1; shift; cd "$(dirname "$0")" || exit 1
[ obj/cpu/T80pa.v -nt ../rtl/T80/T80.vhd ] || ./make_cpu.sh || exit 1
R=../rtl; mkdir -p obj/$n
# Built twice: the first program runs some pictures to see what matters for speed.
make_tb() {
	rm -f obj/$n/*.o obj/$n/*.a
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing $G \
	--top-module top -Mdir obj/$n -o tb -CFLAGS "-O3 -march=native $M $1" -LDFLAGS "$1" tb.vlt top.sv \
	$R/beaminv_board.sv $R/controls.sv $R/paddle.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv fast.sv obj/cpu/T80pa.v tb.cpp || exit 1
}
G="$*"; rm -f obj/$n/*.gcda; case $n in mame) k="mt=1 cd=4"; M=-DMT;; *) k="cd=16";; esac
make_tb "-fprofile-generate -fprofile-update=single"
obj/$n/tb ../../roms/dorachan.bin 3 20 obj/$n/prof $k || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
