#!/bin/sh
# Picture position, pause and coins with the real top level. Needs Verilator 5, GHDL and ROM images as for sim/tb.
#   test_robust.sh [old]         builds obj_robust/tr, and obj_robust_fast/tr with a 12 MHz clock (four times as fast)
cd "$(dirname "$0")" || exit 1
mkdir -p gen; echo '`define BUILD_DATE "000000"' > gen/build_id.v
sed 's/^always@(posedge clk_sys) begin : uio_block/reg kbd_rd, kbd_we, mouse_rd, mouse_we; reg [7:0] kbd_data, mouse_data; reg [8:0] kbd_data_host, mouse_data_host;\n&/' ../sys/hps_io.sv > gen/hps_io.sv
sed -E 's/^([[:space:]]*)alu( *: *T80_ALU)/\1u_alu\2/I' ../rtl/t80/T80.vhd > gen/T80.vhd
[ -s gen/T80pa.v ] || ( cd gen && ghdl -a -fsynopsys -fexplicit --std=08 ../../rtl/t80/T80_Pack.vhd ../../rtl/t80/T80_ALU.vhd ../../rtl/t80/T80_MCode.vhd \
	../../rtl/t80/T80_Reg.vhd T80.vhd ../../rtl/t80/T80pa.vhd && ghdl synth -fsynopsys -fexplicit --std=08 --out=verilog T80pa |
	sed -E 's/\bdo\b/do_/g; s/\\reg /reg_ /g; s/\bmodule t80pa\b/module T80pa_syn/I' > T80pa.v ) || exit 1
sed -n '/^module sync_fix/,/^endmodule/p' ../sys/sys_top.v > gen/sync_fix.v
sed 's/output  *\(\[[0-9:]*\]  *Result\)/output reg \1/' ../sys/hq2x.sv > gen/hq2x.sv    # as Quartus takes it
D=; [ "$1" = old ] && D=-DOLD
one() {   # folder, option
	M=$1; F=$2
	verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-MULTIDRIVEN --x-assign 0 --x-initial 0 --top-module test_robust $D $F -DMISTER_FB=1 -I.. -Igen \
		-CFLAGS "-march=native -std=c++17 $F" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2 OPT_GLOBAL=-O2" -Mdir $M -o tr test_robust.sv ../Arcade-BirdieKing.sv gen/hps_io.sv \
		$(ls ../rtl/*.sv ../rtl/*.v | grep -v pll) ../rtl/jt49/*.v t80pa_gate.v gen/T80pa.v ../sys/arcade_video.v gen/sync_fix.v ../sys/video_freezer.sv \
		../sys/video_mixer.sv ../sys/scandoubler.v gen/hq2x.sv ../sys/gamma_corr.sv ../sys/math.sv "$PWD/test_robust.cpp" > $M.log 2>&1 || { grep -A3 Error $M.log | head -40; exit 1; }
}
one obj_robust
one obj_robust_fast -DFASTSIM
