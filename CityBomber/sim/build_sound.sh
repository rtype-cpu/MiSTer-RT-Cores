#!/bin/sh
# build_sound.sh dir [mame] : the sound board alone; mame = with the timers of MAME
cd "$(dirname "$0")"; O=$1; R=../rtl; mkdir -p $O; [ -f obj/cpu/T80pa.v ] || ./make_cpu.sh
sed 's/^module jtopl(/module jtopl_core(/' $R/jtopl/jtopl.v > $O/jtopl_core.v
T=$R/jtopl/jtopl_timers.v; [ "$2" = mame ] && T=mame_timers.v
verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --x-assign fast --x-initial fast --no-assert --no-timing --top-module sound_top -Mdir $O -o tb_sound \
	sound_top.sv $R/sound.sv $R/k007232.sv $R/k051649.sv $R/ram.sv $O/jtopl_core.v $(ls $R/jtopl/jtopl_*.v | grep -v timers) $T fast.sv obj/cpu/T80pa.v tb_sound.cpp
