#!/bin/sh
# The two general chips on their own: envelope of the sound chip, NMI right after EI. T80V=<other T80pa.v> tests that one
cd "$(dirname "$0")" || exit 1
J=../rtl/jt49; [ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
V="verilator --cc --exe --build -j 1 -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTITOP --x-initial 0"
[ -n "$T80V" ] || $V --top-module chips_top -Mdir obj_env -o tb tb.vlt chips_top.sv $J/*.v tb_env.cpp > obj_env.log 2>&1 && [ -z "$T80V" ] && obj_env/tb
$V --top-module T80pa -Mdir obj_nmi -o tb ${T80V:-obj/cpu/T80pa.v} tb_nmi.cpp > obj_nmi.log 2>&1 && obj_nmi/tb || tail -5 obj_nmi.log
