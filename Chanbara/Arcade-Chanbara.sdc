derive_pll_clocks
derive_clock_uncertainty

# The processor's registers change at two points of its 32 clocks, 8 clocks apart at the
# nearest. Its address and data are taken over 13 clocks later, what it reads is there 9
# clocks before it is used.
set_multicycle_path -setup -from [get_keepers {*|mc6809i:cpu|*}] -to [get_keepers {*|mc6809i:cpu|*}] 6
set_multicycle_path -hold  -from [get_keepers {*|mc6809i:cpu|*}] -to [get_keepers {*|mc6809i:cpu|*}] 5
set_multicycle_path -setup -from [get_keepers {*|mc6809i:cpu|*}] -to [get_keepers {*|board:board|ma[*] *|board:board|md[*] *|board:board|mwr}] 6
set_multicycle_path -hold  -from [get_keepers {*|mc6809i:cpu|*}] -to [get_keepers {*|board:board|ma[*] *|board:board|md[*] *|board:board|mwr}] 5
set_multicycle_path -setup -from [get_keepers {*|board:board|cpu_di[*]}] -to [get_keepers {*|mc6809i:cpu|*}] 6
set_multicycle_path -hold  -from [get_keepers {*|board:board|cpu_di[*]}] -to [get_keepers {*|mc6809i:cpu|*}] 5
