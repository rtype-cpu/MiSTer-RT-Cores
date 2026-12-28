#!/bin/sh
# build.sh rom.bin : needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# Built twice: the first program is run for some frames to see what matters for speed.
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
{ [ -f obj/cpu/T80pa.v ] && [ -z "$(find ../rtl/T80 -newer obj/cpu/T80pa.v)" ]; } || ./make_cpu.sh || exit 1
R=../rtl
sed '/^module T80pa_core/,$ { s/^   input  CLK,/   input  CLK, input CLK_P,/; s/\.clk_n(CLK)/.clk_n(CLK_P)/ }' obj/cpu/T80pa.v > obj/cpu_fast.v
sed 's/^module jt49 (/module jt49_core (/' $R/jt49/jt49.v > obj/jt49_core.v
sed 's/^module msm5232$/module msm5232_core/' $R/msm5232.sv > obj/msm5232_core.sv
sed 's/^T80pa main/T80pa_sim #(0) main/; s/^T80pa sound/T80pa_sim #(1) sound/' $R/ladyfrog_board.sv > obj/board_sim.sv
make_tb() {
	rm -f obj/*.o obj/*.a
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --flatten \
		--top-module top -Mdir obj -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv \
		obj/board_sim.sv obj/msm5232_core.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv \
		obj/jt49_core.v $R/jt49/jt49_*.v fast.sv obj/cpu_fast.v ${TB:-tb}.cpp || exit 1
}
[ -n "$QUICK" ] && { make_tb "-O3"; exit; }
rm -f obj/*.gcda
make_tb "-fprofile-generate -fprofile-update=single"
if [ -n "$TB" ]; then obj/tb "$rom" pause obj/prof 1 1 20; else obj/tb "$rom" 20 obj/prof; fi || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
