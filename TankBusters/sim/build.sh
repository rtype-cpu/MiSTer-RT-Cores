#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# With a ROM image as argument it is built twice, the second time with what a
# short run has shown to be used most: about twice as fast.
R=$([ -n "$1" ] && realpath "$1")
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
build() {
	verilator --cc --exe --build -j 0 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
		--top-module top -Mdir "$1" -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=native $2" -LDFLAGS "$2" \
		-Wno-MULTIDRIVEN "$PWD/tb.vlt" "$PWD/top.sv" ../rtl/board.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/jt49/*.v ../rtl/dpram.sv obj/cpu/T80pa.v "$PWD/tb.cpp"
}
if [ -n "$R" ]; then
	rm -rf obj/prof; build obj/prof "-fprofile-generate -fprofile-update=single" && obj/prof/tb "$R" 40 obj/prof/run rules=1 || exit 1
	P=$PWD/obj/prof; rm -f obj/*.o obj/*.a obj/tb obj/*.gcda; mkdir -p obj/fast
	rm -rf obj/fast/*; cp obj/prof/*.gcda obj/fast/
	build obj/fast "-fprofile-use -fprofile-correction -Wno-missing-profile" && cp obj/fast/tb obj/tb
else
	build obj ""
fi
