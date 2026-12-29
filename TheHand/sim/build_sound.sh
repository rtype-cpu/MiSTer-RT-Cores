#!/bin/sh
cd "$(dirname "$0")" || exit 1
R=../rtl
verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-WIDTH --x-initial 0 -GCK8=700 --top-module sound -Mdir obj_s -o tb -CFLAGS "-O3 -march=native" \
	$R/sound.sv $R/hd38880.sv $R/k48.sv $R/melody.sv $R/dpram.sv sound.vlt tb_sound.cpp
