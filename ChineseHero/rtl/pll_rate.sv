//============================================================================
//  Picks the master clock for the board that is loaded
//
//  Dynamic Ski (12 MHz crystal assumed) needs 48 MHz, Chinese Hero (18.432 MHz)
//  needs 49.152 MHz (as compiled). Both use the same counters, 50 MHz x M / 9
//  with M = 8.64 or 8.84736, so only the fraction of M is rewritten.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module pll_rate
(
	input             clk,              // 50 MHz
	input             want_18m,         // any clock
	input             hold,             // no change while files are loading, any clock

	input             waitrequest,
	output reg        write = 0,
	output reg  [5:0] address = 0,
	output reg [31:0] data = 0
);

localparam [31:0] K_12M = 32'd2748779069;
localparam [31:0] K_18M = 32'd3639383488;

reg [1:0] want_s = 2'b11, hold_s = 2'b11;
reg       done_18m = 1;
reg [19:0] calm = 0;                    // nothing loaded and the same request for 20 ms
reg [2:0] state = 0;

always @(posedge clk) begin
	want_s <= {want_s[0], want_18m};
	hold_s <= {hold_s[0], hold};
	write  <= 0;

	if (hold_s[1] || want_s[1] == done_18m) calm <= 0;
	else if (~&calm) calm <= calm + 1'd1;

	if (state == 0) begin
		if (&calm) begin
			done_18m <= want_s[1];
			state    <= 1;
		end
	end
	else if (!waitrequest) begin
		state <= state + 1'd1;
		case (state)
			1: begin address <= 6'd0; data <= 0;                        write <= 1; end   // wait request mode
			3: begin address <= 6'd7; data <= done_18m ? K_18M : K_12M; write <= 1; end   // fraction of M
			5: begin address <= 6'd2; data <= 0;                        write <= 1; end   // start
			default: ;
		endcase
	end
end

endmodule
