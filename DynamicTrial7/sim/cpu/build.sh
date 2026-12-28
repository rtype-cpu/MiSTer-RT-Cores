#!/bin/bash
# in ~/dt7 on the simulation VM: sim/cpu/build.sh
docker run --rm --name dt7_vb --cpus 3 -u $(id -u):$(id -g) -v ~/dt7:/w -e CCACHE_DISABLE=1 -e HOME=/tmp -w /w/sim/cpu jtsim-flip2 bash -c 'verilator --cc --exe --build -j 3 -O3 --public-flat-rw -Wno-fatal -Wno-lint --top-module v25 -I/w/core/rtl -Mdir obj -o tb -CFLAGS "-O2 -std=c++17" /w/core/rtl/v25.sv tb.cpp > obj.log 2>&1 || { grep -A3 -E "%Error|error" obj.log | head -60; exit 1; }'
