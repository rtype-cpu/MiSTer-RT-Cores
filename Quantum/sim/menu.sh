#!/bin/sh
# menu.sh: builds menu.cpp twice: obj_menu (the whole core, unchanged) and obj_menuq (a quarter of the clocks, no picture); Verilator 5
cd "$(dirname "$0")" || exit 1
cp ../rtl/fx68k/*.mem .
echo '`define BUILD_DATE "261227"' > build_id.v
sed 's/^controls controls/controls #(1) controls/; s/^board board/board #(1) board/' ../Arcade-Quantum.sv > emu_fast.sv
W="-Wno-fatal -Wno-lint -Wno-style -Wno-PROCASSWIRE --x-initial 0 --x-assign fast --noassert +define+MISTER_FB=1 -I.. -I. -I../sys"
SRC="../rtl/fx68k/fx68k.sv ../rtl/fx68k/fx68kAlu.sv ../rtl/fx68k/uaddrPla.sv ../rtl/dpram.sv ../rtl/avg.sv ../rtl/picture.sv ../rtl/pokey.sv ../rtl/nvram.sv ../rtl/board.sv ../rtl/controls.sv ../sys/hps_io.sv menu.sv tb.vlt menu.vlt menu.cpp"
verilator --cc --exe --build -j 4 -O3 $W --top-module menu -Mdir obj_menu -o menu -CFLAGS "-O3 -march=x86-64-v2 -DFAST=0" -MAKEFLAGS OPT_FAST=-O3 ../Arcade-Quantum.sv $SRC 2>&1 | grep -E "rror" -A5
verilator --cc --exe --build -j 4 -O3 $W --top-module menu -Mdir obj_menuq -o menu -CFLAGS "-O3 -march=x86-64-v2 -DFAST=1" -MAKEFLAGS OPT_FAST=-O3 emu_fast.sv $SRC 2>&1 | grep -E "rror" -A5
ls -la obj_menu/menu obj_menuq/menu
