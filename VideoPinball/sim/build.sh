#!/bin/sh
# Needs Verilator 5. The results are sim/obj/tb, sim/objm/tb and sim/objc/cputb
cd "$(dirname "$0")" || exit 1   # run tb from this folder, for ../rtl/table.hex
V="verilator --cc --exe --build -j 4 -O3 -Wno-fatal --x-assign 0 --x-initial 0"
B='../rtl/videopin_board.sv ../rtl/cpu6502.sv ../rtl/sound.sv ../rtl/controls.sv ../rtl/loader.sv ../rtl/dpram.sv'
$V --top-module top -Mdir obj -o tb -CFLAGS "-O3 -march=native" tb.vlt top.sv $B "$PWD/tb.cpp" || exit 1
[ "$1" = all ] && $V --top-module cpu6502 -Mdir objc -o cputb cpu.vlt ../rtl/cpu6502.sv "$PWD/cpu_tb.cpp"
# Same timing of the blanking bit as MAME, to compare whole games: sim/objm/tb
$V --top-module top -GVB_READ=256 -Mdir objm -o tb -CFLAGS "-O3 -march=native" tb.vlt top.sv $B "$PWD/tb.cpp"
