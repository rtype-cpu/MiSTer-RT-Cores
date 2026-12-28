#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# With PGO=<rom image> it is built twice, the second time with the profile of a short run.
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
O=${O:-obj}; R=$O/rtl; mkdir -p $R; for f in ../rtl/*.sv ../rtl/*.vh fast.sv obj/cpu/T80pa.v; do sed 's/\bposedge\b/edge/g' $f > $R/$(basename $f); done
v() { verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --output-split 0 --no-timing --no-assert \
	-I$R $DEF --top-module top -Mdir $O/$1 -o tb -CFLAGS "-march=native $2" -LDFLAGS "-lm $2" -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O3 OPT_SLOW=-O1" tb.vlt top.sv \
	$R/tenspot_board.sv $R/controls.sv $R/names.sv $R/sound.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv $R/fast.sv $R/T80pa.v $PWD/tb.cpp; }
if [ -n "$PGO" ]; then
	rm -rf $O/b; mkdir -p $O
	v b "-fprofile-generate -fprofile-update=single -fprofile-dir=/tmp/p" || exit 1
	$O/b/tb $PGO 25 /tmp/x game=1 in1=0x40 cmp=1 || exit 1
	rm -rf $O/b
	v b "-fprofile-use=/tmp/p -fprofile-partial-training -Wno-missing-profile" || exit 1
else mkdir -p $O; v b "" || exit 1
fi
cp $O/b/tb ${OUT:-obj/tb}
