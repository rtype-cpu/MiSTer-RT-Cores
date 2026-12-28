#!/bin/sh
# needs Verilator 5. The result is sim/obj_board/tb
cd "$(dirname "$0")" || exit 1
cp ../rtl/fx68k/*.mem .
O=${OBJ:-obj_board}; mkdir -p "$O"; R=../rtl
sed 's/^module jtopl(/module jtopl_core(/' $R/jtopl/jtopl.v > $O/jtopl_core.v
sed 's/^module jt03(/module jt03_core(/' $R/jt12/jt03.v > $O/jt03_core.v
sed 's/^module cpu6502$/module cpu6502_core/' $R/cpu6502.sv > $O/cpu6502_core.sv
sed 's/^module fx68k(/module fx68k_core(/' $R/fx68k/fx68k.sv > $O/fx68k_core.sv
make_tb() {
rm -f "${O:?}"/*.o "${O:?}"/*.gch "${O:?}"/*.a "${O:?}"/tb
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --savable \
	--top-module top -Mdir $O -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv sdram_strict.sv \
	$R/bandit_board.sv $R/sound.sv $R/oki6295.sv $R/controls.sv $R/sdram.sv $R/video.sv $R/bac06.sv $R/mxc06.sv $R/video_timing.sv $R/ram.sv $O/cpu6502_core.sv \
	$O/fx68k_core.sv $R/fx68k/fx68kAlu.sv $R/fx68k/uaddrPla.sv \
	$O/jtopl_core.v $R/jtopl/jtopl_*.v $O/jt03_core.v $R/jt12/jt03_acc.v $R/jt12/jt12_*.v $R/jt49/jt49*.v fast.sv tb.cpp
}
# made twice: the second time with the profile of a short run of the first
P=$PWD/$O/prof; mkdir -p "$P"; rm -f "${P:?}"/*.gcda
[ -f "$1" ] || { make_tb " "; exit; }
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $O/tb "$1" 12 "$P/x" && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
