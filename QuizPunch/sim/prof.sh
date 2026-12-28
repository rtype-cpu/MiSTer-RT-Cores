#!/bin/sh
# where the simulation spends its time: prof.sh rom
cd "$(dirname "$0")" || exit 1
J=$(ls ../rtl/jt12/*.v ../rtl/jt49/*.v | grep -v 'jt12/jt12.v\|jt49/jt49_bus')
verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD --x-initial 0 --x-assign fast --noassert --top-module top -Mdir obj_gp -o tb -CFLAGS "-O2 -pg" -LDFLAGS "-lm -pg" tb.vlt top.sv chip.sv ../rtl/quizpun_board.sv ../rtl/timing.sv ../rtl/protection.sv ../rtl/eeprom_93c46.sv ../rtl/m68705p.sv ../rtl/sound.sv ../rtl/sdram.sv ../rtl/ram.sv $J obj/cpu/T80pa.v tb.cpp > obj_gp.log 2>&1
cd obj_gp && ./tb "$1" 15 x nv=/w/out/start.nv && gprof tb gmon.out > gp.txt; head -45 gp.txt
