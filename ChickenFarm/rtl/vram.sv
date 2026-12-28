//============================================================================
//  Two pages of 512 x 240 dots with 15 bits (the board has lines 240-255 too,
//  they can't be seen). 372 blocks of 2048 x 5.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module vram
(
	input             clk,
	input             we,
	input      [17:0] wa,           // page, line, column
	input      [14:0] wd,
	input      [17:0] ra,
	output     [14:0] q             // two clocks after ra
);

localparam SIZE = 253952;           // 124 x 2048
wire ok = (wa[16:13] != 4'hF);

`ifdef VERILATOR
reg [14:0] mem [0:262143];
reg [17:0] ra_d;
reg [14:0] q_r;
assign q = q_r;
always @(posedge clk) begin
	if (we & ok) mem[wa] <= wd;
	ra_d <= ra;
	q_r  <= mem[ra_d];
end
`else
altsyncram #(
	.operation_mode("DUAL_PORT"), .width_a(15), .widthad_a(18), .numwords_a(SIZE), .width_b(15), .widthad_b(18), .numwords_b(SIZE),
	.maximum_depth(2048), .ram_block_type("M10K"), .intended_device_family("Cyclone V"), .lpm_type("altsyncram"),
	.address_reg_b("CLOCK0"), .outdata_reg_b("CLOCK0"), .read_during_write_mode_mixed_ports("DONT_CARE"), .power_up_uninitialized("FALSE"),
	.width_byteena_a(1), .clock_enable_input_a("BYPASS"), .clock_enable_input_b("BYPASS"), .clock_enable_output_b("BYPASS"),
	.address_aclr_b("NONE"), .outdata_aclr_b("NONE")
) ram (
	.clock0(clk), .wren_a(we & ok), .address_a(wa), .data_a(wd), .address_b(ra), .q_b(q),
	.aclr0(1'b0), .aclr1(1'b0), .addressstall_a(1'b0), .addressstall_b(1'b0), .byteena_a(1'b1), .byteena_b(1'b1), .clock1(1'b1),
	.clocken0(1'b1), .clocken1(1'b1), .clocken2(1'b1), .clocken3(1'b1), .data_b(15'd0), .eccstatus(), .q_a(), .rden_a(1'b1), .rden_b(1'b1), .wren_b(1'b0)
);
`endif

endmodule
