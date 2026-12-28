derive_pll_clocks
derive_clock_uncertainty

# core specific constraints

# The processors' registers change once in 32 and once in 64 clocks
set_multicycle_path -from {*|s2650:cpu|*} -to {*|s2650:cpu|*} -setup 4
set_multicycle_path -from {*|s2650:cpu|*} -to {*|s2650:cpu|*} -hold 3
set_multicycle_path -from {*|cpu6800:cpu|*} -to {*|cpu6800:cpu|*} -setup 4
set_multicycle_path -from {*|cpu6800:cpu|*} -to {*|cpu6800:cpu|*} -hold 3
