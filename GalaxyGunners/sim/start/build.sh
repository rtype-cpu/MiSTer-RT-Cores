#!/bin/bash
# build.sh 1 (cab build of the first run) | 2 (build c31b7020) | 3 (now)
cd /w/sim/start; case $1 in 1) R=oldrtl;; 2) R=oldrtl2;; *) R=../../core/rtl;; esac; cp ../../core/rtl/ucode8088.hex .; O=obj$1; mkdir -p $O
{ echo '`verilator_config'; for s in ce_main t3 s_rom rd a din nmi_cnt; do echo "public_flat_rd -module \"galaxygn\" -var \"$s\""; done; echo 'public_flat_rd -module "sdram" -var "ga"'; echo 'public_flat_rd -module "sdram" -var "gfx_ack"'; echo 'public_flat_rd -module "sdram" -var "gfx_ok"'; echo 'public_flat_rd -module "sdram" -var "gfx_q"'
for s in mem old_bl old_cl bad tight early refs hard slow; do echo "public_flat_rw -module \"sdram_strict\" -var \"$s\""; done; } > $O/pub.vlt
verilator --cc --exe --build -j 2 -O3 --no-timing -DV$1 --x-assign fast --x-initial fast -Wno-fatal -Wno-lint --top-module top -Mdir $O -o tb -CFLAGS "-O3 -march=native -std=c++17" $O/pub.vlt top.sv ../sdram_strict.sv $R/{cpu8088,alu8088,ram,galaxygn_mem,sdram,video,galaxygn}.sv ../../core/rtl/jt51/*.v tb.cpp > $O.log 2>&1 || { grep -E "Error|error" $O.log | head -20; exit 1; }
