derive_pll_clocks
derive_clock_uncertainty

# The 6809 moves once in 24 clocks. Its address is taken 6 clocks later, and what it
# reads is steady 5 clocks before it moves again.
set cpu {emu|board|cpu|*}
set_multicycle_path -from [get_registers $cpu] -setup 5
set_multicycle_path -from [get_registers $cpu] -hold 4
set_multicycle_path -to   [get_registers $cpu] -setup 4
set_multicycle_path -to   [get_registers $cpu] -hold 3
