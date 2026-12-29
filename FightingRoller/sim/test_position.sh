#!/bin/sh
# Builds and runs test_position.cpp. usage: test_position.sh [changes]
cd "$(dirname "$0")" && mkdir -p obj/pos || exit 1
verilator --cc --exe --build -Wno-fatal -Wno-lint --top-module video_timing -Mdir obj/pos -o pos ../rtl/video_timing.sv "$PWD/test_position.cpp" -CFLAGS -O2 > obj/pos/build.log 2>&1 || { cat obj/pos/build.log; exit 1; }
./obj/pos/pos "${1:-1000}"
