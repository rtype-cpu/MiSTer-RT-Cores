#!/bin/sh
# needs Verilator 5 and GHDL 4. The result is sim/obj_board/tb
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
cp ../rtl/fx68k/*.mem .
O=obj_board; mkdir -p "$O"; R=../rtl
sed 's/^module jtopl(/module jtopl_core(/' $R/jtopl/jtopl.v > $O/jtopl_core.v
sed 's/^module fx68k(/module fx68k_core(/' $R/fx68k/fx68k.sv > $O/fx68k_core.sv
# the test bench can take turns of the SDRAM away
sed 's/^\(wire  *o_sel = .*\);/\1 \& ~top.mem_busy;/; s/^\(wire  *v_sel = .*\);/\1 \& ~top.mem_busy;/' $R/spbactn_board.sv | sed 's#;  *\& ~top#\& ~top#' > $O/spbactn_board.sv
[ $(grep -c top.mem_busy $O/spbactn_board.sv) = 2 ] || exit 1
make_tb() {
rm -f $O/*.o $O/*.gch $O/*.a $O/tb
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
	--top-module top -Mdir $O -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv \
	$O/spbactn_board.sv $R/sound.sv $R/oki6295.sv $R/controls.sv $R/sdram.sv $R/video.sv $R/video_timing.sv $R/ram.sv \
	$O/fx68k_core.sv $R/fx68k/fx68kAlu.sv $R/fx68k/uaddrPla.sv \
	$O/jtopl_core.v $R/jtopl/jtopl_*.v fast.sv obj/cpu/T80pa.v tb.cpp
}
# made twice: the second time with the profile of a short run of the first
P=$PWD/$O/prof; rm -rf "$P"; mkdir -p "$P"
[ -f "$1" ] || { make_tb ""; exit; }
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $O/tb "$1" 6 "$P/x" && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
