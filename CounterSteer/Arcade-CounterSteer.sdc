derive_pll_clocks
derive_clock_uncertainty

# core specific constraints

# The two 6809 change their registers at two clock enables that are at least 6 clocks
# apart (2 MHz), and their data register changes 12 clocks before the second of them.
# The memory and the registers next to them take address and data at the earliest
# 6 clocks after they have changed.
foreach c {emu:emu|cntsteer_board:board|mc6809is:main|* emu:emu|cntsteer_board:board|mc6809is:sub|*} {
	set_multicycle_path -setup 4 -from [get_registers $c]
	set_multicycle_path -hold  3 -from [get_registers $c]
}
foreach {d c} {emu:emu|cntsteer_board:board|m_din[*] emu:emu|cntsteer_board:board|mc6809is:main|* emu:emu|cntsteer_board:board|s_din[*] emu:emu|cntsteer_board:board|mc6809is:sub|*} {
	set_multicycle_path -setup 4 -from [get_registers $d] -to [get_registers $c]
	set_multicycle_path -hold  3 -from [get_registers $d] -to [get_registers $c]
}
