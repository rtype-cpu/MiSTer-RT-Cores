#!/bin/sh
# build.sh <0|1: fast, without picture> [rom image]   Verilator 5; the result is obj<n>/tb.
# With a ROM image it is built twice, the second time with the profile of a short run (faster).
cd "$(dirname "$0")" || exit 1
cp ../rtl/fx68k/*.mem . ; cp ../rtl/fx68k/*.mem /w/ 2>/dev/null
O=obj$1; P=$PWD/$O.prof
make_tb() {
	rm -f $O/*.o $O/*.gch $O/*.a $O/tb
	verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert -GFAST=$1 \
	--top-module board -Mdir $O -o tb -CFLAGS "-O3 -march=native -DFAST=$1 $2" -LDFLAGS "-lm $2" -MAKEFLAGS OPT_FAST=-O3 \
	../rtl/fx68k/fx68k.sv ../rtl/fx68k/fx68kAlu.sv ../rtl/fx68k/uaddrPla.sv ../rtl/dpram.sv ../rtl/avg.sv ../rtl/picture.sv ../rtl/pokey.sv ../rtl/nvram.sv ../rtl/board.sv tb.vlt tb.cpp
}
[ -z "$2" ] && { make_tb $1 ""; exit; }
rm -rf "$P"; mkdir -p "$P/x"
make_tb $1 "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $O/tb "$2" 0.25 "$P/x" && make_tb $1 "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
