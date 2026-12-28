derive_pll_clocks
derive_clock_uncertainty
source rtl/tms34010/tms34010_core.sdc

# SDRAM: the chip's clock leaves through SDRAM_CLK; tAC 6.0, tOH 2.7, setup 1.5, hold 0.8 ns and 0.3 ns of board
create_generated_clock -name sdram_clk -source [get_pins -compatibility_mode {emu|pll|pll_inst|altera_pll_i|*[2].*|divclk}] [get_ports SDRAM_CLK]
set_input_delay  -clock sdram_clk -max 6.3 [get_ports SDRAM_DQ[*]]
set_input_delay  -clock sdram_clk -min 2.7 [get_ports SDRAM_DQ[*]]
set_output_delay -clock sdram_clk -max 1.8 [get_ports {SDRAM_DQ[*] SDRAM_A[*] SDRAM_BA[*] SDRAM_nRAS SDRAM_nCAS SDRAM_nWE}]
set_output_delay -clock sdram_clk -min -0.8 [get_ports {SDRAM_DQ[*] SDRAM_A[*] SDRAM_BA[*] SDRAM_nRAS SDRAM_nCAS SDRAM_nWE}]
# the data is taken at the second edge of clk_mem after it leaves the chip
set_multicycle_path -setup -end 2 -from [get_clocks sdram_clk] -to [get_clocks {*|pll|pll_inst|altera_pll_i|*[1].*|divclk}]
