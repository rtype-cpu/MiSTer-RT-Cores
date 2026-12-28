derive_pll_clocks
derive_clock_uncertainty

# The 100.2 MHz and 50.1 MHz clocks come from one PLL and are timed together.

# SDRAM (after Arcade-JalecoMS32_MiSTer). The chip's clock is the PLL's
# third output, the 100.2 MHz clock turned 180 degrees.
set sdram_tAC   6.0
set sdram_tOH   2.7
set sdram_tDS   1.5
set sdram_tDH   0.8
set sdram_board 0.5
set sdram_board_min 0.1
create_generated_clock -name sdram_clk_pin -source [get_pins -compatibility_mode {*pll|pll_inst|altera_pll_i|general[2].gpll~PLL_OUTPUT_COUNTER|divclk}] [get_ports {SDRAM_CLK}]
set_input_delay -clock sdram_clk_pin -max [expr {$sdram_tAC + $sdram_board}]     [get_ports {SDRAM_DQ[*]}]
set_input_delay -clock sdram_clk_pin -min [expr {$sdram_tOH + $sdram_board_min}] [get_ports {SDRAM_DQ[*]}]
set sdram_dq_regs [get_registers {*sdram:u_sdram|dq_in[*]}]
set_multicycle_path -setup 2 -from [get_clocks {sdram_clk_pin}] -to $sdram_dq_regs
set_multicycle_path -hold  1 -from [get_clocks {sdram_clk_pin}] -to $sdram_dq_regs
set sdram_outs [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_DQ[*] SDRAM_DQML SDRAM_DQMH SDRAM_nRAS SDRAM_nCAS SDRAM_nWE SDRAM_nCS SDRAM_CKE}]
set_output_delay -clock sdram_clk_pin -max [expr {$sdram_tDS + $sdram_board}]      $sdram_outs
set_output_delay -clock sdram_clk_pin -min [expr {-$sdram_tDH + $sdram_board_min}] $sdram_outs

# The 68000 is enabled on every third or fourth clock (one phase each); these are the paths its author names.
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|microAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|microAddr[*]}] 1
set_multicycle_path -start -setup -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|nanoAddr[*]}] 2
set_multicycle_path -start -hold  -from [get_keepers {*|fx68k:cpu|Ir[*]}] -to [get_keepers {*|fx68k:cpu|nanoAddr[*]}] 1
