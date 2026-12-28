derive_pll_clocks
derive_clock_uncertainty

# core specific constraints
# fx68k: the microcode has more than one clock (see fx68k.txt); its two phases are at least two clocks apart
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|microAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|microAddr[*]}] 1
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|nanoAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|nanoAddr[*]}] 1

# 6809: cen_Q comes 15 clocks after cen_E and cen_E 5 clocks after cen_Q; what leaves the processor is used three
# clocks later at the earliest, and its data has been there for two
set C {*|sound_board:*snd|mc6809is:cpu|*}
set_multicycle_path -setup 4 -from [get_keepers $C] -to [get_keepers $C]
set_multicycle_path -hold  3 -from [get_keepers $C] -to [get_keepers $C]
set_multicycle_path -setup 2 -from [get_keepers {*|sound_board:*snd|din[*]}] -to [get_keepers $C]
set_multicycle_path -hold  1 -from [get_keepers {*|sound_board:*snd|din[*]}] -to [get_keepers $C]
