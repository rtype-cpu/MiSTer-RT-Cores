#!/bin/sh
# needs Verilator 5 and GHDL 4. The result is sim/obj_board/tb
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
cp ../rtl/fx68k/*.mem .
O=obj_board; mkdir -p "$O"; R=../rtl
sed 's/^module fx68k(/module fx68k_core(/' $R/fx68k/fx68k.sv > $O/fx68k_core.sv
build() { verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
	--top-module top -Mdir $O -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv \
	$R/jongbou_board.sv $R/mcu.sv $R/dial.sv $R/sound.sv $R/video.sv $R/video_timing.sv $R/ram.sv \
	$O/fx68k_core.sv $R/fx68k/fx68kAlu.sv $R/fx68k/uaddrPla.sv $R/jt49/jt49*.v fast.sv obj/cpu/T80pa.v tb.cpp; }
# compiled twice: the second time with what a short run showed
rm -f $O/*.o $O/*.a $O/*.gcda $O/tb
build -fprofile-generate && $O/tb /w/roms/jongbou.bin ${PGO:-6} /tmp/x && rm -f $O/*.o $O/*.a $O/tb && build "-fprofile-use -Wno-missing-profile"
