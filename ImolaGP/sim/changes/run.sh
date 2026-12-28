#!/bin/sh
cd "$(dirname "$0")/../.." && verilator --cc --exe --build -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint --top-module frame -Mdir sim/obj_changes -o tb rtl/frame.sv sim/changes/chg.cpp > /dev/null && sim/obj_changes/tb "$@"
