#!/bin/sh
# The sound board alone, see tb_sound.cpp. The result is sim/obj_sound/tb_sound
cd "$(dirname "$0")" || exit 1
R=../rtl
verilator --cc --exe --build -j 2 -O3 -CFLAGS "-O3 -march=native" -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --noassert --top-module sound_board \
	-Mdir obj_sound -o tb_sound -I$R/jt65c02 $R/sound_board.sv $R/dpram.sv $R/jt65c02/*.v $R/jt12/*.v $R/jt49/*.v "$PWD/tb_sound.cpp"
