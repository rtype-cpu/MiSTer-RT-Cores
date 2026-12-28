#!/bin/sh
# the sound board alone; run build.sh first (it makes the processor)
cd "$(dirname "$0")" || exit 1; R=../rtl
sed 's/^module T65$/module T65_core/' obj/cpu/T65.v > obj/cpu/T65_core.v
verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-timing --no-assert \
	--top-module sound -Mdir obj/snd -o ../sndtb -CFLAGS "-O2 " -MAKEFLAGS "OPT_FAST=-O3" snd.vlt \
	$R/sound.sv $R/bram.sv $(ls $R/jt12/*.v | grep -v jt03.v) $R/jt49/*.v obj/cpu/T65_core.v $R/jt12/jt03.v fast.sv $PWD/snd.cpp > obj/build_snd.log 2>&1 || { grep -E "Error|error" obj/build_snd.log | head; exit 1; }
echo built snd
