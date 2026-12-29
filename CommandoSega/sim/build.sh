#!/bin/sh
# build.sh rom.bin : needs Verilator 5 and GHDL 4. The result is sim/obj/tb
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl; P=$PWD/obj/prof
sed "s/^module ay8910/module ay8910_core/" $R/ay8910.sv > obj/ay_core.sv
make_tb() {
	rm -f obj/*.o obj/*.a obj/*.gch
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
		+define+SIM_DOT=${DOT:-2} --top-module top -Mdir obj -o tb -CFLAGS "-O3 -march=native -DDOT=${DOT:-2} $1" -LDFLAGS "$1" tb.vlt top.sv \
		$R/commsega_board.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv obj/ay_core.sv obj/cpu/T80pa.v tb.cpp || exit 1
}
# FAST=1: one pass, for a quick check; the full build runs about 1.5 times as fast
if [ -n "$FAST" ]; then make_tb "-O2"; g++ -O2 -march=native -o obj/model model.cpp; exit; fi
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P"
obj/tb "$rom" 12 "$P/x" || exit 1
make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"

g++ -O2 -march=native -o obj/model model.cpp
