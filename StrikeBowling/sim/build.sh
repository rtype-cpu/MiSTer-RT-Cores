#!/bin/sh
# Needs Verilator 5. The result is sim/obj/tb
# With a ROM image as argument it is built twice, the second time with what a
# short run has shown to be used most.
R=$([ -n "$1" ] && realpath "$1")
cd "$(dirname "$0")" || exit 1
build() {
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
		--top-module top -Mdir "$1" -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=native $2" -LDFLAGS "$2" \
		"$PWD/tb.vlt" "$PWD/top.sv" ../rtl/strikebowling_board.sv ../rtl/video_timing.sv ../rtl/dpram.sv ../rtl/cpu8080.sv ../rtl/jt49/*.v "$PWD/tb.cpp"
}
if [ -n "$R" ]; then
	rm -rf obj; mkdir -p obj/prof; build obj/prof "-fprofile-generate -fprofile-update=single" && obj/prof/tb "$R" 60 obj/prof/run || exit 1
	mkdir -p obj/fast; cp obj/prof/*.gcda obj/fast/
	build obj/fast "-fprofile-use -fprofile-correction -Wno-missing-profile" && cp obj/fast/tb obj/tb
else
	build obj "-O3"
fi
