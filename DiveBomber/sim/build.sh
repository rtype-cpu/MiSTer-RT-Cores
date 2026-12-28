#!/bin/sh
# Needs Verilator 5 and GHDL. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
mkdir -p obj
if [ ! -s obj/t80s.v ]; then
	for f in T80_ALU T80_MCode T80_Reg T80 T80s; do
		# GHDL wants "entity" in direct instantiations, equal lengths and an instance name that does not collide
		sed -e 's/^\(\s*\)alu *: *work/\1alu_unit : work/' -e 's/: *work\.T80/: entity work.T80/' -e 's/ioq and x"7"/ioq and "000000111"/' ../rtl/T80/$f.vhd > obj/$f.vhd
		ghdl -a -fsynopsys --std=08 --workdir=obj obj/$f.vhd || exit 1
	done
	ghdl --synth -fsynopsys --std=08 --workdir=obj --out=verilog T80s 2> obj/ghdl.log > obj/t80s.v || { cat obj/ghdl.log; exit 1; }
	sed -i 's/u0_\\reg /u0_reg /g' obj/t80s.v            # GHDL writes a name that is not legal Verilog
fi
verilator --cc --exe --build -j 3 -O3 --noassert -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 \
	+1364-2005ext+v --top-module sim_top -Mdir obj -o tb -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1" \
	public.vlt sim_top.sv sdram_model.sv ../rtl/divebomb_board.sv ../rtl/sdram.sv ../rtl/psac.sv ../rtl/sprites.sv \
	../rtl/video_timing.sv ../rtl/sn76489.sv ${DPRAM:-../rtl/dpram.sv} ../rtl/coin_pulse.sv obj/t80s.v tb.cpp
