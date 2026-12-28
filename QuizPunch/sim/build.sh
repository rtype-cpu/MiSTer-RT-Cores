#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj_tb/tb. build.sh [rom image: made again with the profile of a short run]
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
J=$(ls ../rtl/jt12/*.v ../rtl/jt49/*.v | grep -v 'jt12/jt12.v\|jt49/jt49_bus')
P=$PWD/obj_prof
make_tb() {
	rm -f obj_tb/*.o obj_tb/*.gch obj_tb/*.a obj_tb/tb
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD --x-initial 0 --x-assign fast --noassert \
	--top-module top -Mdir obj_tb -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "-lm $1" \
	tb.vlt top.sv chip.sv ../rtl/quizpun_board.sv ../rtl/timing.sv ../rtl/shorter.sv ../rtl/coins.sv ../rtl/protection.sv ../rtl/cop402.sv ../rtl/eeprom_93c46.sv ../rtl/m68705p.sv ../rtl/sound.sv ../rtl/sdram.sv ../rtl/ram.sv $J obj/cpu/T80pa.v tb.cpp
}
if [ -z "$1" ]; then make_tb ""; exit; fi
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && obj_tb/tb "$1" 8 "$P/x" nv=/w/out/start.nv && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
