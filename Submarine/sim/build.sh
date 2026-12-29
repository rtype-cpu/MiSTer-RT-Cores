#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# Built twice: the second build uses the profile of a short run (PGO=rom image).
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl; O=${O:-obj}
v() { verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --output-split 0 --no-timing --no-assert \
	--top-module top -Mdir $O/$1 -o tb -CFLAGS "-march=native $2" -LDFLAGS "-lm $2" -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O3 OPT_SLOW=-O1" tb.vlt top.sv \
	$R/submarine_board.sv $R/controls.sv $R/sound.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv \
	$R/jt49/*.v fast.sv obj/cpu/T80pa.v $PWD/tb.cpp; }
if [ -n "$PGO" ]; then
	rm -rf $O/b; mkdir -p $O
	v b "-fprofile-generate -fprofile-update=single -fprofile-dir=/tmp/p" || exit 1
	$O/b/tb $PGO 3 /tmp/x mame=1 pics=1
	rm -rf $O/b   # same folder again, the profile goes by the name of the object files
	v b "-fprofile-use=/tmp/p -fprofile-partial-training" || exit 1
	cp $O/b/tb ${OUT:-obj/tb}
else v b "" && cp $O/b/tb ${OUT:-obj/tb}
fi
