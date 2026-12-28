#!/bin/bash
# build2.sh : simulator of the whole core -> obj_tb2/tb2
cd "$(dirname "$0")"; verilator -Wno-fatal --cc --exe --build -j 2 -O3 --x-initial 0 --x-assign fast --noassert -CFLAGS "-O3" -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O3" --top-module fastinv --Mdir obj_tb2 -o tb2 tb2.vlt ../rtl/*.sv tb2.cpp > obj_tb2.log 2>&1 || { grep -E "%Error|error:" obj_tb2.log | head -30; exit 1; }
grep '%Warning' obj_tb2.log | sort | uniq | head -${W:-20}; echo built
