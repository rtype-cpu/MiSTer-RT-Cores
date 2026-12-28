#!/bin/sh
# Needs Verilator 5. Makes sim/obj/tb and tb_real (real timing) and sim/obj/tb_mame (MAME's timing)
cd "$(dirname "$0")" || exit 1
mkdir -p obj
for n in 0 1; do
	verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style \
		--top-module top -GMAME=$n -Mdir obj/m$n -o tb --x-assign fast --x-initial fast --noassert -CFLAGS "-march=native" -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O2" tb.vlt top.sv \
		../rtl/safarir_board.sv ../rtl/controls.sv ../rtl/pause_sync.sv ../rtl/sound.sv ../rtl/video_timing.sv ../rtl/dpram.sv ../rtl/cpu8080.sv tb.cpp > obj_$n.log 2>&1 || { cat obj_$n.log; exit 1; }
	rm -f obj_$n.log
done
cp -f obj/m0/tb obj/tb; cp -f obj/m1/tb obj/tb_mame
# the same with tb_real.cpp, for Pause and H/V Position
verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style \
	--top-module top -GMAME=0 -Mdir obj/real -o tb --x-assign fast --x-initial fast --noassert -CFLAGS "-march=native" -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O2" tb.vlt top.sv \
	../rtl/safarir_board.sv ../rtl/controls.sv ../rtl/pause_sync.sv ../rtl/sound.sv ../rtl/video_timing.sv ../rtl/dpram.sv ../rtl/cpu8080.sv tb_real.cpp > obj_r.log 2>&1 || { cat obj_r.log; exit 1; }
rm -f obj_r.log; cp -f obj/real/tb obj/tb_real
