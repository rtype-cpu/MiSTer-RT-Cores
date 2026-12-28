#!/bin/sh
# build.sh <rom image>: needs Verilator 5 and GHDL 4; sim/obj_tb/tb is made twice, the second time with the profile of a short run
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80s.v ] || { mkdir -p obj/cpu; cp ../../core/sim/obj/cpu/T80s.v obj/cpu/; } || exit 1; cp ../rtl/ucode8086.hex .
P=$PWD/obj_prof
make_tb() {
	rm -f obj_tb/*.o obj_tb/*.gch obj_tb/*.a obj_tb/tb
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert --no-timing \
	--top-module top -Mdir obj_tb -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	-DSND_FAST tb.vlt top_fast.sv ../../core/sim/z80_sim.sv ../rtl/redline.sv ../rtl/snd186.sv ../rtl/i8254.sv ../rtl/cpu8086.sv ../rtl/alu8086.sv ../rtl/eeprom93c46.sv ../rtl/ram.sv ../rtl/jt49/*.v obj/cpu/T80s.v tb_all.cpp
}
[ -n "$QUICK" ] && { make_tb -g0; exit; }
rm -rf "$P"; mkdir -p "$P/x"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && obj_tb/tb "$1" 150 "$P/x" mame=1 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
