#!/bin/sh
# Verilator 5; the result is sim/obj/tb, made twice: the second time with the profile of a short run.   build.sh <rom image>
cd "$(dirname "$0")" || exit 1
cp ../rtl/fx68k/*.mem .
O=${OBJ:-obj}; P=$PWD/$O.prof
make_tb() {
	rm -f $O/*.o $O/*.gch $O/*.a $O/tb
	verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --no-timing --x-initial 0 --x-assign fast --noassert ${EXTRA} --savable -DSIMLOG \
	--top-module simtop -GSOUND=${SOUND:-1} -GSDR=${SDR:-1} -Mdir $O -o tb -CFLAGS "-O3 -march=native $([ "${SDR:-1}" = 1 ] && echo -DSDRCHIP) $1" -LDFLAGS "-lm $1" -MAKEFLAGS OPT_FAST=-O3 \
	../rtl/fx68k/fx68k.sv ../rtl/fx68k/fx68kAlu.sv ../rtl/fx68k/uaddrPla.sv ../rtl/mc6809is.v ../rtl/pia6821.sv ../rtl/hc55516.sv ../rtl/dpram.sv \
	$(ls ../rtl/jt51/*.v | grep -v fir) ../rtl/ptm6840.sv ../rtl/video.sv ../rtl/sound_board.sv ../rtl/sdram.sv $([ "${SDR:-1}" = 1 ] && echo sdram_strict.sv) ../rtl/board.sv ../rtl/controls.sv ../rtl/coin_pulse.sv simtop.sv tb.cpp
}
[ -z "$1" ] && { make_tb ""; exit; }
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $O/tb "$1" "$P/x" 4 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
