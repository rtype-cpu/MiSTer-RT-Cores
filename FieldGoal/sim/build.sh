#!/bin/sh
# obj_mame/tb: the board with MAME's interrupts and processor clock, compared with a recording; obj_own/tb: with its own timing
cd "$(dirname "$0")" || exit 1
one() { n=$1; src=$2; shift 2; verilator --cc --exe --build -j 2 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --noassert --top-module fgoal_board "$@" -Mdir obj_$n -o tb \
  -CFLAGS "-O3 ${ARCH:--march=native} -std=c++20" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2" tb.vlt ../rtl/fgoal_board.sv ../rtl/cpu6800.sv ../rtl/fgoal_sound.sv ../rtl/dpram.sv "$PWD/$src" > obj_$n.log 2>&1 || { grep -E "rror" -A4 obj_$n.log | head -40; exit 1; }; }
for w in ${*:-mame own fast}; do case $w in
mame) one mame tb_mame.cpp -GMAME=1 -GDIV=2 & ;;
own)  one own tb_own.cpp & ;;                                           # as in the core, four clocks for each crystal tick
pos)  one pos tb_pos.cpp & ;;
fast) one fast tb_own.cpp -GDIV=2 -CFLAGS -DDIV=2 & ;;                  # the same with two clocks, for the long run
snd) verilator --cc --exe --build -j 2 -O3 -Wno-fatal --top-module fgoal_sound -Mdir obj_snd -o tb -CFLAGS '-O3 ${ARCH:--march=native}' ../rtl/fgoal_sound.sv "$PWD/tb_snd.cpp" > obj_snd.log 2>&1 || grep -E rror obj_snd.log ;;
top|four) mkdir -p obj_inc; printf '`define BUILD_DATE "000000"\n' > obj_inc/build_id.v
  verilator --cc --exe --build -j 4 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --noassert --top-module emu +define+MISTER_FB=1 +incdir+obj_inc +incdir+.. -Mdir obj_$w -o tb \
  -CFLAGS "-O3 ${ARCH:--march=native} -std=c++20" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2" tb_top.vlt ../Arcade-FieldGoal.sv stubs.sv ../rtl/knob.sv ../rtl/coin_pulse.sv ../rtl/fgoal_board.sv ../rtl/cpu6800.sv ../rtl/fgoal_sound.sv ../rtl/dpram.sv "$PWD/tb_$w.cpp" > obj_$w.log 2>&1 || grep -E "rror" -A4 obj_$w.log | head -40 ;;
esac; done; wait; ls -la obj_*/tb
