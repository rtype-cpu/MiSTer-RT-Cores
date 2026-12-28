#!/bin/sh
# build.sh rom.bin short|sound|full : needs Verilator 5. The result is sim/obj/tb_<speed>
# short: the game program without pictures and sound. sound: both programs without pictures. full: everything as it is.
rom=$(realpath "$1"); S=$2; H=1; [ "$S" = full ] && H=0; N=; [ "$S" = short ] && N=-DNOSOUND; J=${J:-2}
cd "$(dirname "$0")" || exit 1
P=; [ -n "$PROF" ] && P="-pg -fno-inline-functions"
R=../rtl; V=$R/video.sv; [ $H = 1 ] && V=short.sv; SND=$R/sound.sv; [ -n "$N" ] && SND=; O=obj/$S${PROF:+_prof}; mkdir -p $O
sed "s/^module jt03(/module jt03_core(/; s/^module jt03 /module jt03_core /" $R/jt12/jt03.v > $O/jt03_core.v
sed 's/^module jtopl(/module jtopl_core(/' $R/jtopl/jtopl.v > $O/jtopl_core.v
sed 's/^module mc6809is$/module mc6809is_core/' $R/mc6809is.v > $O/mc6809is_core.v
verilator --cc --exe --build -j $J -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
	--top-module top $N $DEF -GSHORT=$H -Mdir $O -o tb -CFLAGS "-O3 $MARCH $P $N -DSHORT=$H" -LDFLAGS "-O3 $P" tb.vlt top.sv \
	$R/darwin_board.sv $SND $R/controls.sv $V $R/video_timing.sv $R/dpram.sv $R/rom.sv $O/mc6809is_core.v $O/jt03_core.v $R/jt12/jt03_acc.v $R/jt12/jt12_*.v $R/jt49/*.v \
	$O/jtopl_core.v $R/jtopl/jtopl_*.v fast.sv tb.cpp || exit 1
[ -n "$PROF" ] && exit
cp $O/tb obj/tb_$S && obj/tb_$S "$rom" 10 $O/run && echo built $S
