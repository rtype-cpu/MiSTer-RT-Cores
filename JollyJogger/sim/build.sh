#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# build.sh profile <image> <game> first runs 40 pictures of a game to make it faster.
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
b() { rm -f obj/*.o obj/*.a obj/tb; verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module board -Mdir obj -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	-Wno-MULTIDRIVEN tb.vlt ../rtl/board.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/jt49/*.v ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp; }
if [ "$1" = profile ]; then
	rm -f obj/*.gcda; b "-fprofile-generate" && ./obj/tb "$2" "$3" 40 obj/prof every=1000 && b "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
else b ""; fi
