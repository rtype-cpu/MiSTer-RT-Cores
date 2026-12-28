derive_pll_clocks
derive_clock_uncertainty

# The Z80 moves once in 4 clocks, the i8751 once in 6 and the 65C02 once in 8.
# Only paths that begin and end in the same processor are given more time.
foreach cpu {{emu|board|z80|*} {emu|board|mcu|*} {emu|board|sound_board|cpu|*}} {
	set_multicycle_path -from [get_registers $cpu] -to [get_registers $cpu] -setup 2
	set_multicycle_path -from [get_registers $cpu] -to [get_registers $cpu] -hold 1
}
# the i8751's RAM is written on its own steps too
set_multicycle_path -from [get_registers {emu|board|mcu|*}] -to [get_registers {emu|board|mcu_memory|*ram_rtl*}] -setup 2
set_multicycle_path -from [get_registers {emu|board|mcu|*}] -to [get_registers {emu|board|mcu_memory|*ram_rtl*}] -hold 1
