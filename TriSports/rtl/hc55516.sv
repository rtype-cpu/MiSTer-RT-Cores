//============================================================================
//  Harris HC-55516 speech decoder (CVSD), numbers as in MAME's hc55516.cpp
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module hc55516
(
	input                    clk,
	input                    reset,
	input                    rise,      // the bit clock goes up / down
	input                    fall,
	input                    din,       // valid with rise and with fall
	input                    fz_n,      // 0: silence
	output reg signed [15:0] sound
);

reg         [2:0] bits;
reg        [11:0] syl;
reg signed  [9:0] level;

wire frozen = ((level >= 10'sd384) & ~din) | ((level <= -10'sd384) & din);

wire        nbit = fz_n ? din : ~bits[0];
wire  [2:0] nbits = {bits[1:0], nbit};
wire        same = (&nbits) | (~|nbits);
wire [11:0] nsyl = syl + {6'd0, ~syl[11:6]} + (same ? 12'd0 : 12'hFC1);

wire signed [9:0] inv  = ~level;
wire signed [9:0] leak = (inv >>> 4) + 10'sd1;
wire signed [9:0] step = (syl[11:6] < 2) ? 10'sd2 : $signed({4'd0, syl[11:6]});
wire signed [9:0] next = level + (rise ? leak : bits[0] ? -step : step);

always @(posedge clk) begin
	if (rise) begin
		bits <= nbits;
		if (!frozen) syl <= nsyl;
	end
	if ((rise | fall) & ~frozen) level <= next;
	sound <= {level, ~level[9], level[8:4]};
	if (reset) begin
		bits <= 0; syl <= 12'h03F; level <= 0;
	end
end

endmodule
