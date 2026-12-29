//============================================================================
//  Birdie King 3 protection: 68705 with a latch in each direction
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mcu
(
	input            clk,
	input            ce,          // 750 kHz, one CPU cycle
	input            reset,

	input            host_wr,
	input            host_rd,
	input      [7:0] host_din,
	output reg [7:0] host_dout,
	output     [1:0] status,      // [1] answer ready, [0] ready for data

	output    [10:0] rom_addr,
	input      [7:0] rom_data
);

reg        host_flag, mcu_flag;
reg  [7:0] host_latch;
reg  [7:0] pb_old;

wire [7:0] pa_out, pa_ddr, pb_out, pb_ddr;
wire [7:0] pb     = pb_out | ~pb_ddr;
wire [7:0] pa_in  = pb[1] ? 8'hFF : host_latch;
wire [7:0] pa_pin = (pa_out | ~pa_ddr) & pa_in;

assign status = {mcu_flag, ~host_flag};

always @(posedge clk) begin
	pb_old <= pb;
	if (host_rd) mcu_flag <= 0;
	if (!pb[2])  mcu_flag <= 1;
	if (pb_old[2] & ~pb[2]) host_dout <= pa_pin;

	if (pb[1] & ~pb_old[1]) host_flag <= 0;
	if (host_wr) begin
		host_flag  <= 1;
		host_latch <= host_din;
	end
	if (reset) begin
		host_flag  <= 0;
		mcu_flag   <= 0;
		host_latch <= 8'hFF;
		host_dout  <= 8'hFF;
		pb_old     <= 8'hFF;
	end
end

mc68705p3 cpu
(
	.clk(clk), .ce(ce), .reset(reset), .int_n(~host_flag),
	.port_a_out(pa_out), .port_a_in(pa_in), .port_a_ddr(pa_ddr),
	.port_b_out(pb_out), .port_b_in(8'hFF), .port_b_ddr(pb_ddr),
	.port_c_out(), .port_c_in({6'h3F, ~mcu_flag, host_flag}), .port_c_ddr(),
	.rom_addr(rom_addr), .rom_data(rom_data)
);

endmodule
