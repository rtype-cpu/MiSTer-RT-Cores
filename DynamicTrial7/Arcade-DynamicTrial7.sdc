derive_pll_clocks
derive_clock_uncertainty

# core specific constraints
# fx68k: the microcode has more than one clock (see fx68k.txt); its two phases are at least two clocks apart
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:*cpu|Ir[*]}] -to [get_keepers {*|fx68k:*cpu|microAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:*cpu|Ir[*]}] -to [get_keepers {*|fx68k:*cpu|microAddr[*]}] 1
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:*cpu|Ir[*]}] -to [get_keepers {*|fx68k:*cpu|nanoAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:*cpu|Ir[*]}] -to [get_keepers {*|fx68k:*cpu|nanoAddr[*]}] 1
