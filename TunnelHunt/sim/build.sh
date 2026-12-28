#!/bin/sh
# Needs Verilator 5. The results are sim/obj/tb, sim/objf/tb without rgb and wav (faster) and
# sim/objm/tb with the processor speed of MAME, for long comparisons of what the program does
# With a ROM image as argument the programs are tuned with a short run first (GCC profile).
cd "$(dirname "$0")" || exit 1
make_one() {   # folder, FAST, compiler options
verilator --cc --exe --build -j 2 -O3 -Wno-fatal --x-assign fast --x-initial 0 --noassert -GFAST=$2 -GMAME=$([ $1 = objm ] && echo 1 || echo 0) --top-module top -Mdir $1 -o tb \
  -CFLAGS "-O3 -march=native $3" -LDFLAGS "${3:--O3}" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1" \
  tb.vlt top.sv ../rtl/tunhunt_board.sv ../rtl/controls.sv ../rtl/cpu6502.sv ../rtl/pokey.sv ../rtl/dpram.sv ../rtl/video_out.sv ../rtl/sound.sv "$PWD/tb.cpp"
}
one() {
	rm -rf $1; [ -z "$3" ] && { make_one $1 $2 ""; return; }
	make_one $1 $2 -fprofile-generate && $1/tb "$3" 8 $1/x rgb=$((1-$2)) wav=$((1-$2)) && rm -f $1/*.o $1/*.a $1/tb && make_one $1 $2 "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
}
one obj 0 "$1" & one objf 1 "$1" & one objm 1 "$1" & wait
