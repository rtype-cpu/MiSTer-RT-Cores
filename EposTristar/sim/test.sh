#!/bin/sh
# Builds the position, pause and shorter picture tests: sim/obj/pos/test_position, sim/obj/shorter/test_shorter, sim/obj/pause<step>/test_pause
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
V="verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0"
$V --top-module video_timing -Mdir obj/pos -o test_position -CFLAGS "-O3" ../rtl/video_timing.sv "$PWD/test_position.cpp" || exit 1
for s in 4 1; do
	$V -GSTEP=$s --top-module tristar_board -Mdir obj/pause$s -o test_pause -CFLAGS "-O3 -march=x86-64-v2 -DSTEPS=$s" \
		tb.vlt ../rtl/tristar_board.sv ../rtl/video_timing.sv ../rtl/coin_queue.sv ../rtl/dpram.sv ../rtl/jt49/*.v obj/cpu/T80pa.v "$PWD/test_pause.cpp" || exit 1
done
$V --top-module shorter_top -Mdir obj/shorter -o test_shorter -CFLAGS "-O3 -march=x86-64-v2" \
	tb.vlt shorter_top.sv ../rtl/shorter_picture.sv ../rtl/tristar_board.sv ../rtl/video_timing.sv ../rtl/coin_queue.sv ../rtl/dpram.sv ../rtl/jt49/*.v obj/cpu/T80pa.v "$PWD/test_shorter.cpp" || exit 1
