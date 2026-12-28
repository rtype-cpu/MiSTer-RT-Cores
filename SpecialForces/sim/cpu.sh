#!/bin/sh
# cpu.sh <MAME's s2650.cpp> [blocks] : the processor alone against MAME's
S=$(realpath "$1"); cd "$(dirname "$0")" || exit 1; mkdir -p obj; python3 make_ref2650.py "$S" obj/ref2650.h || exit 1
verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-style --public-flat-rw --top-module s2650 -Mdir obj/cpu -o tb -CFLAGS "-O2 -I.." ../rtl/s2650.sv tb_cpu.cpp > obj/cpu.log 2>&1 || { grep -E "rror" obj/cpu.log | head -20; exit 1; }
for s in 1 2 3; do obj/cpu/tb $s ${2:-3000} & done; wait
