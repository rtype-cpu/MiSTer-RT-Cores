derive_pll_clocks
derive_clock_uncertainty

# The 68000 works on every eighth clock; these are the paths its author names.
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|microAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|microAddr[*]}] 1
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|nanoAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|nanoAddr[*]}] 1
