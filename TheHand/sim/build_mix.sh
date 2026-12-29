#!/bin/sh
cd "$(dirname "$0")" || exit 1
R=../rtl
verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-WIDTH --x-initial 0 --top-module sound -Mdir obj_x -o tb -CFLAGS "-O3 -march=native" \
	$R/sound.sv $R/hd38880.sv $R/k48.sv $R/melody.sv $R/dpram.sv tb_mix.cpp
