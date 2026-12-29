#!/bin/sh
# Needs Verilator 5 and GHDL. Results:
#   sim/obj/tb       as built for the FPGA, 48 MHz
#   sim/obj_fast/tb  the same with a 12 MHz clock, four times as fast, no sound
#   sim/obj_mame/tb  12 MHz, with MAME's frame rate (60 Hz) and no wait states
#   sim/obj_snd/tb   the same with 48 MHz, for the sound (audio=1); only with: build.sh snd
cd "$(dirname "$0")" || exit 1
mkdir -p gen
# GHDL makes the same name for ALU_Q and for port Q of the ALU, so the copy has another label
sed -E 's/^([[:space:]]*)alu( *: *T80_ALU)/\1u_alu\2/I' ../rtl/t80/T80.vhd > gen/T80.vhd
( cd gen && ghdl -a -fsynopsys -fexplicit --std=08 ../../rtl/t80/T80_Pack.vhd ../../rtl/t80/T80_ALU.vhd ../../rtl/t80/T80_MCode.vhd \
	../../rtl/t80/T80_Reg.vhd T80.vhd ../../rtl/t80/T80pa.vhd &&
	ghdl synth -fsynopsys -fexplicit --std=08 --out=verilog T80pa |
	sed -E 's/\bdo\b/do_/g; s/\\reg /reg_ /g; s/\bmodule t80pa\b/module T80pa_syn/I' > T80pa.v ) || exit 1
one() {
	verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 \
		--top-module birdieking_board -GMAME_TIMING=$1 -GFAST=$2 -Mdir $3 -o tb -CFLAGS "-march=native -DSTEP=$4" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2 OPT_GLOBAL=-O2" public.vlt \
		../rtl/birdieking_board.sv ../rtl/video_timing.sv ../rtl/moving.sv ../rtl/pc3259.sv ../rtl/mcu.sv ../rtl/mc68705p3.v \
		../rtl/sound_board.sv ../rtl/analog.sv ../rtl/dpram.sv ../rtl/jt49/*.v t80pa_gate.v gen/T80pa.v tb.cpp > $3.log 2>&1 || { tail -30 $3.log; return 1; }
}
if [ "$1" = snd ]; then one 1 0 obj_snd 1; exit; fi
one 0 0 obj 1 & A=$!
one 0 1 obj_fast 4 & B=$!
one 1 1 obj_mame 4 & C=$!
wait $A && wait $B && wait $C
