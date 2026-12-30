#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# With PGO=<rom image> it is built twice, the second time with the profile of a short run.
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl; O=${O:-obj}
v() { verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --output-split 0 --no-timing --no-assert \
	--top-module top -Mdir $O/$1 -o tb -CFLAGS "-DSIM $ARCH $2" -LDFLAGS "-lm $2" -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O3 OPT_SLOW=-O1" tb.vlt top.sv \
	$R/marinedt_board.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/shorter.sv $R/dpram.sv $R/rom.sv fast.sv obj/cpu/T80pa.v $PWD/${TB:-tb.cpp}; }
if [ -n "$PGO" ]; then
	rm -rf $O/b; mkdir -p $O
	v b "-fprofile-generate -fprofile-update=single -fprofile-dir=$O/p" || exit 1
	$O/b/tb $PGO 30 $O/x || exit 1
	rm -rf $O/b
	v b "-fprofile-use=$O/p -fprofile-partial-training -Wno-missing-profile" || exit 1
else mkdir -p $O; v b "" || exit 1
fi
cp $O/b/tb ${OUT:-obj/tb}
