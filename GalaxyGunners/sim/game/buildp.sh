#!/bin/bash
cd /w/sim/game; mkdir -p objp; cp /w/core/rtl/ucode8088.hex .
{ echo '`verilator_config'; for s in sa sdout nmi_cnt late late_rom torn ym_we; do echo "public_flat_rd -module \"galaxygn\" -var \"$s\""; done; } > pub.vlt
verilator --cc --exe --build -j 2 -O3 --x-assign fast --x-initial fast -Wno-fatal -Wno-lint --top-module top -LDFLAGS -pg -Mdir objp -o tb -CFLAGS "-pg -O3 -march=native -std=c++17" pub.vlt top.sv ../sdram_model.sv ../../core/rtl/{cpu8088,alu8088,ram,sdram,video,galaxygn,galaxygn_mem}.sv ../../core/rtl/jt51/*.v tb.cpp > obj.log 2>&1 || { grep -E "Error|error" obj.log | head -20; exit 1; }
