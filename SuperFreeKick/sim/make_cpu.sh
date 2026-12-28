#!/bin/sh
# Turns the VHDL processor into Verilog for the simulation. Needs GHDL 4.
cd "$(dirname "$0")" || exit 1
mkdir -p obj/cpu && cd obj/cpu || exit 1
for f in T80_ALU T80_MCode T80_Reg T80 T80pa; do
	sed -e 's/\balu : work/alu_i : work/' -e 's/: work\.T80/: entity work.T80/' -e 's/(ioq and x"7")/(ioq and "000000111")/' ../../../rtl/T80/$f.vhd > $f.vhd
done
O="--std=08 -fsynopsys -fexplicit"
ghdl -a $O T80_ALU.vhd T80_MCode.vhd T80_Reg.vhd T80.vhd T80pa.vhd || exit 1
ghdl --synth $O --out=verilog T80pa > T80pa.v || exit 1
sed -i -e 's/\bdo\b/do_out/g' -e 's/u0_\\reg /u0_reg /g' T80pa.v
# the refresh register gets a name of its own, tb.cpp sets it
R=$(sed -n 's/^ *assign r = \(n[0-9]*_q\); .*/\1/p' T80pa.v | head -1)
sed -i -e "s/\b$R\b/refresh_q/g" -e 's/^\( *reg \[7:0\] refresh_q\)/\1 \/*verilator public_flat_rw*\//' T80pa.v; grep -n refresh_q T80pa.v
