#!/bin/sh
# Turns the VHDL processor into Verilog for the simulation. Needs GHDL 4.
cd "$(dirname "$0")" || exit 1
mkdir -p obj/cpu && cd obj/cpu || exit 1
O="--std=08 -fsynopsys -fexplicit"
cp ../../../rtl/T65/*.vhd .
sed -i 's/\b[aA][lL][uU] *: /alu_i : /' T65.vhd
ghdl -a $O T65_Pack.vhd T65_ALU.vhd T65_MCode.vhd T65.vhd || exit 1
ghdl --synth $O --out=verilog T65 > T65.v || exit 1
sed -i -e 's/\bdo\b/do_out/g' -e 's/\bbreak\b/brk/g' T65.v
