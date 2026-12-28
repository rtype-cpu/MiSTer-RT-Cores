derive_pll_clocks
derive_clock_uncertainty

# core specific constraints

# The two 6809 change their registers at two of 32 clocks, 8 and 24 clocks apart,
# and their data register changes 8 clocks before the first of them. The memory and
# the chips next to them take the address and the data at the earliest 8 clocks
# after they have changed.
foreach c {emu:emu|darwin_board:board|mc6809is:cpu|* emu:emu|darwin_board:board|sound:sound|mc6809is:cpu|*} {
	set_multicycle_path -setup 4 -from [get_registers $c]
	set_multicycle_path -hold  3 -from [get_registers $c]
}
foreach {d c} {emu:emu|darwin_board:board|din[*] emu:emu|darwin_board:board|mc6809is:cpu|* emu:emu|darwin_board:board|sound:sound|din[*] emu:emu|darwin_board:board|sound:sound|mc6809is:cpu|*} {
	set_multicycle_path -setup 4 -from [get_registers $d] -to [get_registers $c]
	set_multicycle_path -hold  3 -from [get_registers $d] -to [get_registers $c]
}
