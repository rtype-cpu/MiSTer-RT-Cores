#!/bin/sh
cd "$(dirname "$0")"; verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --top-module IKAOPLL -GFULLY_SYNCHRONOUS=1 -GFAST_RESET=1 -GALTPATCH_CONFIG_MODE=0 -GUSE_PIPELINED_MULTIPLIER=1 -Mdir obj -o tb ../../rtl/opll/*.v tb.cpp > obj.log 2>&1 || tail obj.log
for a in "1 100 12" "12 100 12" "12 0 12" "1 100 8" "12 100 30"; do obj/tb $a & done; wait
