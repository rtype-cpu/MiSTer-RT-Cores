#!/bin/bash
# build.sh : simulator of the board alone -> obj_tb/tb
cd "$(dirname "$0")"; verilator -Wno-fatal --cc --exe --build -j 2 -O3 --x-initial 0 --x-assign fast --noassert -CFLAGS "-O3" -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O3" --top-module fi_machine --Mdir obj_tb -o tb tb.vlt ../rtl/fi_machine.sv ../rtl/fi_ram.sv ../rtl/i8085.sv ../rtl/i8257.sv ../rtl/i8259.sv tb.cpp > obj_tb.log 2>&1 || { grep -E "%Error|error:" obj_tb.log | head -30; exit 1; }
grep '%Warning' obj_tb.log | sort | uniq | head -${W:-20}; echo built
