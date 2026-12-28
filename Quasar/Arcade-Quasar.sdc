derive_pll_clocks
derive_clock_uncertainty

# core specific constraints

# The processor's registers change once in 32 clocks
set_multicycle_path -from {*|s2650:cpu|*} -to {*|s2650:cpu|*} -setup 4
set_multicycle_path -from {*|s2650:cpu|*} -to {*|s2650:cpu|*} -hold 3

# The sound processor's once in 143
set_multicycle_path -from {*|mcs48:cpu|*} -to {*|mcs48:cpu|*} -setup 4
set_multicycle_path -from {*|mcs48:cpu|*} -to {*|mcs48:cpu|*} -hold 3
