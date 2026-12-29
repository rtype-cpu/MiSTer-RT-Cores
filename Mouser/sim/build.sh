#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj_tb/tb, made twice: the second time with the profile of a short run
# build.sh <rom image>
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
P=$PWD/obj_prof
make_tb() {
	rm -f obj_tb/*.o obj_tb/*.gch obj_tb/*.a obj_tb/tb
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert \
	--top-module mouser_board -Mdir obj_tb -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	tb.vlt ../rtl/mouser_board.sv ../rtl/mouser_timing.sv ../rtl/mouser_video.sv ../rtl/ay8910.sv ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp
}
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && obj_tb/tb "$1" 25 "$P/x" as=1 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint --x-initial 0 --top-module mouser_timing -Mdir obj_sync -o sync_change ../rtl/mouser_timing.sv sync_change.cpp && obj_sync/sync_change 1000
