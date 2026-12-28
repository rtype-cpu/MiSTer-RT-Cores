#!/bin/sh
# makes supertank_coin.sv: the board with the coin conditioners in front of the inputs
cd "$(dirname "$0")"
sed 's/^\(\tinput  *\[7:0\] \)inputs,/\1inputs_raw,/; s/^reg \[3:0\] div = 0;/wire [7:0] inputs;\ncoinwrap cw(.clk(clk),.in(inputs_raw),.out(inputs));\n&/' ../core/rtl/supertank.sv > supertank_coin.sv
