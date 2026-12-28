// In place of rtl/cpu6502.sv: puts writes on the bus that tb_show.cpp hands over, one in each processor cycle
module cpu6502
(
	input             clk, ce, reset, irq_n, nmi_n,
	output     [15:0] addr,
	input       [7:0] din,
	output      [7:0] dout,
	output            we,
	output            sync
);
reg [15:0] p_addr = 16'h5000;
reg  [7:0] p_data = 0;
reg        p_we = 0;
assign addr = p_addr, dout = p_data, we = p_we, sync = 0;
endmodule
