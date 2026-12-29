#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# With a ROM image as argument it is built twice, the second time with the profile of a short run (faster).
cd "$(dirname "$0")" || exit 1
O=${OBJ:-obj}
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
P=$PWD/$O/prof
make_tb() {
	rm -f $O/*.o $O/*.gch $O/*.a $O/tb
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module top -Mdir $O -o tb --x-assign fast --noassert ${FULL:+-DFULL_CLOCK} -CFLAGS "-O3 -march=native ${FULL:+-DFULL_CLOCK} $1" -LDFLAGS "$1" -Wno-MULTIDRIVEN \
	tb.vlt top.sv ../rtl/board.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/hc55516.sv ../rtl/effects.sv ../rtl/controls.sv ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp
}
[ -z "$1" ] && { make_tb ""; exit; }
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && (cd "$P" && "$OLDPWD/$O/tb" "$OLDPWD/$1" 25 "$P/x" mame=1 every=100) && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
