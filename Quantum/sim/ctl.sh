#!/bin/sh
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --top-module controls -Mdir obj_ctl -o tb -CFLAGS -O2 ../rtl/controls.sv ctl.cpp 2>&1 | grep -E "%Error|rror:"; obj_ctl/tb
