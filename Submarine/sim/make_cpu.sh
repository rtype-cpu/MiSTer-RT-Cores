#!/bin/sh
# Turns the VHDL processor into Verilog for the simulation. Needs GHDL 4.
cd "$(dirname "$0")" || exit 1
mkdir -p obj/cpu && cd obj/cpu || exit 1
for f in T80_ALU T80_MCode T80_Reg T80 T80pa; do
	sed -e 's/\balu : work/alu_i : work/' -e 's/: work\.T80/: entity work.T80/' -e 's/(ioq and x"7")/(ioq and "000000111")/' ../../../rtl/T80/$f.vhd > $f.vhd
	# the inner processor gets a clock of its own, see fast.sv
	[ $f = T80pa ] && sed -i -e 's/CLK_n   => CLK,/CLK_n   => CLKU,/' -e 's/^\(\s*\)CLK\s*: in  std_logic;/\1CLK, CLKU : in std_logic;/' $f.vhd
done
O="--std=08 -fsynopsys -fexplicit"
ghdl -a $O T80_ALU.vhd T80_MCode.vhd T80_Reg.vhd T80.vhd T80pa.vhd || exit 1
ghdl --synth $O --out=verilog T80pa > T80pa.v || exit 1
sed -i -e "s/\bdo\b/do_out/g" -e "s/u0_\\\\reg /u0_reg /g" -e "s/^module T80pa$/module T80pa_core/" T80pa.v
