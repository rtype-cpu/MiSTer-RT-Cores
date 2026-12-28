#!/bin/bash
# build.sh <clocks per dot, 1 or 8> : builds the test in obj<n>. Works on copies in which the core is as Quartus sees it.
cd "$(dirname "$0")" || exit 1; M=$1; C=../..; rm -rf obj$M src$M; mkdir src$M
for f in $C/rtl/*.sv $C/Arcade-R2DTank.sv; do sed "s/VERILATOR/R2D_FAST_CLOCK/; s/parameter MULT = 8/parameter MULT = $M/" $f > src$M/$(basename $f); done
echo '`define BUILD_DATE "261227"' > src$M/build_id.v; mkdir -p src$M/sys; cp $C/sys/emu_ports.vh src$M/sys/
verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -Wno-PROCASSWIRE --x-initial 0 --x-assign fast --noassert \
	--top-module savetop -Mdir obj$M -o tb -Isrc$M save.vlt savetop.sv src$M/*.sv $C/rtl/mc6809is.v $C/rtl/jt49/*.v $C/sys/hps_io.sv tb.cpp > obj$M.log 2>&1 || { grep -E "%Error|error" obj$M.log | head -20; exit 1; }
