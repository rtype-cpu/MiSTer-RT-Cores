#!/bin/sh
# build_emu.sh : the whole core with the SDRAM, sim/obj_emu/emu_tb (TB=reset_tb: that bench; ARCH=-march=native only where it is built and run; after build.sh or make_cpu.sh and its sed line, which makes the processor's Verilog)
cd "$(dirname "$0")" || exit 1; R=../rtl; mkdir -p obj_emu; echo '`define BUILD_DATE "000000"' > obj_emu/build_id.v
sed 's/if (rtimer == 9.d359) rfsh_need <= 1;/if (rtimer == 9'"'"'d359 || emu_top.busy) rfsh_need <= 1;/' $R/sdram.sv > obj_emu/sdram_sim.sv; grep -c 'emu_top.busy' obj_emu/sdram_sim.sv || exit 1
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --flatten --top-module emu_top -Mdir obj_emu -o ${TB:-emu_tb} -CFLAGS "-O3 $ARCH" \
	-Iobj_emu -I.. emu_top.sv ../Arcade-LadyFrog.sv $R/ladyfrog_board.sv $R/msm5232.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv obj_emu/sdram_sim.sv $R/jt49/jt49*.v obj/cpu_fast.v ${TB:-emu_tb}.cpp
