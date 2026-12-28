#!/bin/bash
# build_hpos.sh [older crtc.sv]: against that file (module renamed) instead of this one at offset 0
cd "$(dirname "$0")"; mkdir -p obj_hpos; R=crtc; P='.pause(1'"'"'b0), .hpos(5'"'"'sd0),'; X=
if [ -n "$1" ]; then sed 's/^module crtc /module crtc_old /' "$1" > obj_hpos/crtc_old.sv; R=crtc_old; P=; X=obj_hpos/crtc_old.sv; fi
verilator --cc --exe --build -j 4 -O3 --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal "-DREF=$R" "-DREFPOS=$P" --Mdir obj_hpos --top-module crtc_pair crtc_pair.sv ../rtl/crtc.sv $X tb_hpos.cpp -CFLAGS -O2 -o tb_hpos
