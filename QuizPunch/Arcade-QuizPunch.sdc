derive_pll_clocks
derive_clock_uncertainty

# SDRAM: the chip has the inverted 48 MHz clock, its data are taken at the falling edge two clocks after the command
set sys_clk {emu|pll|pll_inst|altera_pll_i|general[0].gpll~PLL_OUTPUT_COUNTER|divclk}
create_generated_clock -name SDRAM_CLK_OUT -source [get_pins $sys_clk] -invert [get_ports SDRAM_CLK]
set_input_delay  -clock SDRAM_CLK_OUT -max 6.4 [get_ports SDRAM_DQ[*]]
set_input_delay  -clock SDRAM_CLK_OUT -min 3.2 [get_ports SDRAM_DQ[*]]
set_output_delay -clock SDRAM_CLK_OUT -max 1.5 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_DQ[*] SDRAM_DQM* SDRAM_n*}]
set_output_delay -clock SDRAM_CLK_OUT -min -0.8 [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_DQ[*] SDRAM_DQM* SDRAM_n*}]
