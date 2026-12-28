//============================================================================
//  The clocks of the two boards from one PLL
//
//  8 x pixel clock: 11 MHz x 4 = 44 MHz for the Tristar 8000 and
//  22.1184 MHz x 2 = 44.2368 MHz for the Tristar 9000. The PLL multiplies
//  50 MHz by 8 and a fraction and divides by 10. Only the fraction changes.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module clock
(
	input      clk_50,
	input      t9000,
	output     clk,
	output     locked,
	output     busy          // hold the board in reset
);

localparam [31:0] K_8000 = 32'd3435973837, K_9000 = 32'd3639383488;

wire [63:0] to_pll, from_pll;
pll pll
(
	.refclk(clk_50), .rst(1'b0), .outclk_0(clk), .locked(locked),
	.reconfig_to_pll(to_pll), .reconfig_from_pll(from_pll)
);

wire        waitrequest;
reg         write = 0;
reg   [5:0] address = 0;
reg  [31:0] data = 0;
pll_cfg pll_cfg
(
	.mgmt_clk(clk_50), .mgmt_reset(1'b0), .mgmt_waitrequest(waitrequest),
	.mgmt_read(1'b0), .mgmt_readdata(), .mgmt_write(write), .mgmt_address(address), .mgmt_writedata(data),
	.reconfig_to_pll(to_pll), .reconfig_from_pll(from_pll)
);

// mode register 0 (wait for each step), fraction 7, start 2
reg  [1:0] want = 0;
reg        have = 0;
reg  [2:0] state = 0;
reg [19:0] settle = '1;
always @(posedge clk_50) begin
	want <= {want[0], t9000};
	if (settle != 0) settle <= settle - 1'd1;
	if (!waitrequest) begin
		write <= 0;
		if (state != 0) state <= state + 1'd1;
		case (state)
			3'd0: if (want[1] != have) begin have <= want[1]; state <= 1; end
			3'd1: begin address <= 6'd0; data <= 0; write <= 1; end
			3'd3: begin address <= 6'd7; data <= have ? K_9000 : K_8000; write <= 1; end
			3'd5: begin address <= 6'd2; data <= 0; write <= 1; end
			default: ;
		endcase
	end
	if (state != 0 || !locked) settle <= '1;
end

reg [1:0] sync = '1;
always @(posedge clk) sync <= {sync[0], settle != 0};
assign busy = sync[1];

endmodule
