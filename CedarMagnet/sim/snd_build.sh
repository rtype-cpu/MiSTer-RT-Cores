#!/bin/sh
# snd_build.sh [mame]: after build.sh; the result is sim/obj_snd<name>/tb
#   mame: the sample clock as in MAME, where every new time constant starts the count again at once (the Z80 CTC takes it at the next zero)
cd "$(dirname "$0")" || exit 1; R=../rtl; O=obj_snd$1; mkdir -p $O; cp $R/sound.sv $O/
case "$1" in
mame) sed -i -e 's/zc0\[2\]/mzc/g' -e 's/^wire \[3:0\] zc0;/`include "snd_mame.vh"\n&/' $O/sound.sv; cp snd_mame.vh $O/; grep -q snd_mame $O/sound.sv || exit 1;;
esac
sed 's/^module jt49 (/module jt49_core (/' $R/jt49/jt49.v > $O/jt49_core.v
verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --top-module snd_top -Mdir $O -I$O -o tb -CFLAGS "-O3 -march=x86-64-v3 -I../obj_cpu" snd_top.sv \
	$R/cpu.sv $O/sound.sv $R/z80pio.sv $R/z80ctc.sv $R/msm5205.sv $R/dpram.sv $O/jt49_core.v $R/jt49/jt49_*.v fast.sv snd_tb.cpp cpu.cpp ../obj_cpu/libVcpu.a
