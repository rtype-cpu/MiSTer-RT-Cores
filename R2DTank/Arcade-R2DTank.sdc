derive_pll_clocks
derive_clock_uncertainty

# The 6809 takes its data at one of 64 clocks (dot 3) and changes its registers at
# another (dot 7), so its inner paths have at least 16 clocks.
set_multicycle_path -setup 8 -from {emu:emu|board:board|mc6809is:maincpu|*} -to {emu:emu|board:board|mc6809is:maincpu|*}
set_multicycle_path -hold  7 -from {emu:emu|board:board|mc6809is:maincpu|*} -to {emu:emu|board:board|mc6809is:maincpu|*}
set_multicycle_path -setup 8 -from {emu:emu|board:board|mdi_r[*]} -to {emu:emu|board:board|mc6809is:maincpu|*}
set_multicycle_path -hold  7 -from {emu:emu|board:board|mdi_r[*]} -to {emu:emu|board:board|mc6809is:maincpu|*}
