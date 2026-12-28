#!/bin/sh
# build.sh mame|board [short] : needs Verilator 5 and GHDL 4. The result is sim/obj/tb_<timing>
T=$1; M=0; [ "$T" = mame ] && M=1; V=../rtl/video.sv; [ "$2" = short ] && { T=$1_short; V=short.sv; }; [ "${DOT:-2}" = 8 ] && T=${T}8; J=${J:-2}; cd "$(dirname "$0")" || exit 1; mkdir -p obj
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
make_tb() {
	verilator --cc --exe --build -j $J -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
		--top-module top -GAS_MAME=$M -GDOT=${DOT:-2} -Mdir obj/$T -o tb -CFLAGS "-O3 -DAS_MAME=$M -DDOTS=${DOT:-2} $1" -LDFLAGS "-O3 $1" tb.vlt top.sv \
		$R/merlin_board.sv $R/controls.sv $V $R/video_timing.sv $R/dpram.sv $R/sn76489a.sv fast.sv obj/cpu/T80pa.v tb.cpp || exit 1
}
rm -rf obj/$T; make_tb "-fprofile-generate -fprofile-update=single"
obj/$T/tb ../../roms/rom.bin 30 obj/$T/run || exit 1
rm -f obj/$T/*.o obj/$T/*.a obj/$T/*.gch
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
cp obj/$T/tb obj/tb_$T && echo built $T
