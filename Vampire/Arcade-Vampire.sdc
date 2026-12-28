derive_pll_clocks
derive_clock_uncertainty

# The registers of both processors only change with enables that are at least
# 8 clocks of 48 MHz apart.
set_multicycle_path -setup 2 -from {emu|board|main_cpu|*} -to {emu|board|main_cpu|*}
set_multicycle_path -hold  1 -from {emu|board|main_cpu|*} -to {emu|board|main_cpu|*}
set_multicycle_path -setup 2 -from {emu|board|sound_cpu|*} -to {emu|board|sound_cpu|*}
set_multicycle_path -hold  1 -from {emu|board|sound_cpu|*} -to {emu|board|sound_cpu|*}
