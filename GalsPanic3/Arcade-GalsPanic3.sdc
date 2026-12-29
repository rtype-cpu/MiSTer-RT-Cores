derive_pll_clocks
derive_clock_uncertainty

# SDRAM: the chip has the inverted 57.27 MHz clock, its data is taken at the falling edge
create_generated_clock -name SDRAM_CLK_OUT -source [get_pins {emu|pll|pll_inst|altera_pll_i|general[0].gpll~PLL_OUTPUT_COUNTER|divclk}] -invert [get_ports SDRAM_CLK]
set_input_delay  -clock SDRAM_CLK_OUT -max 6.4 [get_ports SDRAM_DQ[*]]
set_input_delay  -clock SDRAM_CLK_OUT -min 3.2 [get_ports SDRAM_DQ[*]]
set_output_delay -clock SDRAM_CLK_OUT -max 1.5 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_DQ[*] SDRAM_DQM* SDRAM_n*}]
set_output_delay -clock SDRAM_CLK_OUT -min -0.8 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_DQ[*] SDRAM_DQM* SDRAM_n*}]
