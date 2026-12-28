#!/bin/bash
cd /w/sim/game; O=${OBJ:-obj}; R=${RTL:-../../core/rtl}; mkdir -p $O; cp /w/core/rtl/ucode8088.hex .
# the same memory controller with a register that makes it wait, for the reset test
sed 's/if (op == IDLE) begin/if (op == IDLE \&\& !hold) begin/; s/^localparam \[2:0\] NOP/reg hold \/* verilator public_flat_rw *\/ = 0;\n&/' /w/core/rtl/sdram.sv > sdram_hold.sv; grep -c hold sdram_hold.sv

{ echo '`verilator_config'; for s in sa sdout nmi_cnt late late_rom torn ym_we ce_main t3 s_rom rd a din; do echo "public_flat_rd -module \"galaxygn\" -var \"$s\""; done; echo "public_flat_rd -module \"video\" -var \"pal_ra\""; echo "public_flat_rd -module \"sdram\" -var \"rom_ok\""; } > pub.vlt
verilator --cc --exe --build -j 2 -O3 --x-assign fast --x-initial fast -Wno-fatal -Wno-lint --top-module top -Mdir $O -o tb -CFLAGS "-O3 -march=native -std=c++17" pub.vlt top.sv ../sdram_model.sv ../../core/rtl/{cpu8088,alu8088,ram,galaxygn_mem}.sv sdram_hold.sv $R/{video,galaxygn}.sv ../../core/rtl/jt51/*.v tb.cpp > $O.log 2>&1 || { grep -E "Error|error" $O.log | head -20; exit 1; }
