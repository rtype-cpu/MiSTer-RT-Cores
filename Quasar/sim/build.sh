#!/bin/sh
# Needs Verilator 5. sim/obj1/tb follows MAME's rules, sim/obj0/tb0 is the core as built, sim/obj3/tb0q the same without sound (faster), sim/obj2/tbs the sound board alone.
cd "$(dirname "$0")" || exit 1
# To save time the copy for the simulation takes one clock on every change of clk.
mkdir -p rtl1 && for f in quasar_board s2650 s2636 mcs48 sound shorter dpram; do sed 's/@(posedge clk)/@(clk)/' ../rtl/$f.sv > rtl1/$f.sv; done
R="tb.vlt rtl1/quasar_board.sv rtl1/s2650.sv rtl1/s2636.sv rtl1/mcs48.sv rtl1/sound.sv rtl1/shorter.sv rtl1/dpram.sv"
F="--cc --exe --build -j 2 -O3 --noassert -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0"
one() { verilator $F "$@" -CFLAGS "-O3 -march=native" -MAKEFLAGS OPT_FAST=-O3 $R; }
one --top-module quasar_board -GMAME=1 -GSOUND=0 -Mdir obj1 -o tb tb.cpp && \
one --top-module quasar_board -GMAME=0 -Mdir obj0 -o tb0 tb0.cpp && \
one --top-module quasar_board -GMAME=0 -GSOUND=0 -Mdir obj3 -o tb0q tb0.cpp && \
one --top-module sound -Mdir obj2 -o tbs tb_sound.cpp
# sim/obj4/tbp: pause and picture position, with the sound board
[ $? = 0 ] && one --top-module quasar_board -GMAME=0 -Mdir obj4 -o tbp -CFLAGS -DWITH_SOUND tb_pause.cpp
