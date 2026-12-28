#!/bin/bash
cd /w/sim/snd; mkdir -p obj; cp /w/core/rtl/ucode8088.hex .; echo '`verilator_config' > pub.vlt; echo 'public_flat_rd -module "jt51_reg" -var "cur"' >> pub.vlt
verilator --cc --exe --build -j 2 -O3 --x-assign fast --x-initial fast -Wno-fatal -Wno-lint --top-module top -Mdir obj -o tb -CFLAGS "-O3 -march=native -std=c++17" pub.vlt top.sv ../../core/rtl/{cpu8088,alu8088}.sv ../../core/rtl/jt51/*.v tb.cpp > obj.log 2>&1 || { grep -E "Error|error" obj.log | head -20; exit 1; }
