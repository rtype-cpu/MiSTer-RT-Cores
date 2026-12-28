#!/bin/sh
# Tests NMI against EI and RETN on the processor alone. Uses the Verilog that
# make_cpu.sh writes. usage: t80_nmi.sh [T80pa.v]
H=$(cd "$(dirname "$0")" && pwd); V=$(realpath "${1:-$H/obj/cpu/T80pa.v}"); D=$(mktemp -d)
cd "$D" && verilator --cc --exe --build -j 2 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --top-module T80pa -Mdir o -o t "$V" "$H/t80_nmi.cpp" > log 2>&1 || { tail log; exit 1; }
./o/t; rm -r "$D"
