#!/bin/sh
# pause.sh <rom image> <pauses> <seed>   needs obj/cpu/T80pa.v (make_cpu.sh)
cd "$(dirname "$0")" || exit 1
J=../rtl/jt49
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
[ -n "$RUN" ] || verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert +define+NO_VIDEO --top-module pause_top -Mdir obj_pause -o tb \
	-CFLAGS "-O3 -march=native" tb.vlt pause_top.sv ../rtl/controls.sv ../rtl/superwng_board.sv ../rtl/superwng_timing.sv ../rtl/dpram.sv \
	$J/jt49.v $J/jt49_bus.v $J/jt49_div.v $J/jt49_eg.v $J/jt49_exp.v $J/jt49_noise.v $J/jt49_cen.v obj/cpu/T80pa.v tb_pause.cpp > obj_pause.log 2>&1 || { tail -20 obj_pause.log; exit 1; }
[ -n "$2" ] && obj_pause/tb "$@"   # the image with its full path
