#!/bin/sh
# build.sh mame|board : needs Verilator 5 and GHDL 4. The result is sim/obj_<kind>/tb
# STRICT=STRICT sim/build.sh board: with a second SDRAM chip that follows the data sheet and only listens
# STRICT=LATELOCK sim/build.sh board: that chip gives the data; for lock=<clocks> oldbl=<burst length left by the core before>
# mame: 60.00 Hz and MAME's rules, to compare number by number. board: the core as it is.
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
O=obj_${1:?}; mkdir -p "$O"; R=../rtl
P="-GPD=6 -GHT=512 -GVT=264 -GMAME=0"; D="-DPD=6 -DHT=512 -DVT=264"; [ $1 = mame ] && { P="-GPD=5 -GHT=640 -GVT=250 -GMAME=1"; D="-DPD=5 -DHT=640 -DVT=250"; }
sed 's/^module jtopl(/module jtopl_core(/' $R/jtopl/jtopl.v > $O/jtopl_core.v
V() { verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
	--top-module top $P -Mdir $O$1 -o tb -CFLAGS "${STRICT:+-DS_$STRICT} -O3 -march=x86-64-v3 $D $2" -LDFLAGS "-O3 $2" tb.vlt top.sv \
	$R/discoboy_board.sv $R/sound.sv $R/msm5205.sv $R/controls.sv $R/sdram.sv $R/video.sv $R/video_timing.sv $R/shorter.sv $R/dpram.sv $R/rom.sv \
	$O/jtopl_core.v $R/jtopl/jtopl_*.v fast.sv obj/cpu/T80pa.v ${STRICT:++define+$STRICT sdram_strict.sv} tb.cpp; }
# built twice: a short run in between shows the compiler what is used most
G=$PWD/$O/gcda; rm -rf $G; [ -n "$2" ] && { V _g "-fprofile-generate -fprofile-update=single -fprofile-dir=$G -fprofile-prefix-path=$PWD/${O}_g"; ${O}_g/tb "$2" 12 $O/p > /dev/null; mkdir -p $G; find $G ${O}_g -name '*.gcda' | head -3; }
V "" "$([ -n "$2" ] && echo "-fprofile-use=$G -fprofile-prefix-path=$PWD/$O -fprofile-partial-training -Wno-missing-profile -Wno-coverage-mismatch")"
