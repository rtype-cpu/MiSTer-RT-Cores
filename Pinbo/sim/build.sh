#!/bin/sh
# build.sh rom.bin : needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# Built twice: the first program is run for some frames to see what matters for speed.
rom=$(realpath "$1"); lrom=$(realpath "$2"); cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
sed 's/^module T80pa$/module T80pa_core/' obj/cpu/T80pa.v > obj/T80pa_core.v
sed -e 's/cpu6502 ropecpu/cpu6502 #(0) ropecpu/' -e 's/cpu6502 sndcpu/cpu6502 #(0) sndcpu/' $R/board.sv > obj/board_sim.sv
for m in cpu6502 ay8910 sn76489; do sed "s/^module $m\b/module ${m}_core/" $R/$m.sv > obj/${m}_core.sv; done
make_tb() {
	rm -f obj/*.o obj/*.a
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --top-module top -Mdir obj -o tb \
	-CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv gated.sv obj/board_sim.sv $R/sprites.sv $R/controls.sv $R/coin_pulse.sv $R/video_timing.sv $R/dpram.sv obj/cpu6502_core.sv obj/ay8910_core.sv obj/sn76489_core.sv obj/T80pa_core.v tb.cpp || exit 1
}
rm -f obj/*.gcda
make_tb "-fprofile-generate -fprofile-update=single"
obj/tb "$rom" 20 obj/prof || exit 1
obj/tb "$lrom" 20 obj/prof lasso=1 || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
rm -f obj/prof.*
