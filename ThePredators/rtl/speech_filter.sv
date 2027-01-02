//============================================================================
//  The Predators, the filter behind the speech chip
//
//  From a related board: the sound section of Williams' System 11 processor
//  board, drawing 16-8947 revision C, sheet 3 (Road Kings manual). It has the same
//  processor, addresses, PIA wiring, converter and speech chip as the sound board of
//  The Predators, whose own drawing is not known.
//   1. 43K, 180K, 36K, 1800 pF, 180 pF:  3473 Hz, Q 0.69
//   2. 27K, 27K, 15K, 4700 pF, 1200 pF:  3330 Hz, Q 0.70
//   3. 2.7K, 10K, 0.047 uF:              1593 Hz, one pole
//  The gain of 4.2 is left to the mixer.
//  The filter follows the schematic of this related board; MAME does not model it.
//
//  Steps of 750 kHz, one multiplier. A stage: low += f * band, high = in - low -
//  band / Q, band += f * high, with f = 2 sin(pi * frequency / 750 kHz).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module speech_filter
(
	input                    clk,      // 48 MHz
	input                    reset,
	input      signed [16:0] in,
	output reg signed [16:0] out
);

reg        [5:0] n = 0;
reg signed [31:0] low1 = 0, band1 = 0, low2 = 0, band2 = 0, low3 = 0;     // 12 bits behind the point
reg signed [31:0] m;
reg signed [17:0] k;
reg signed [49:0] p;
wire signed [31:0] d = 32'(p >>> 16);
always @(posedge clk) begin
	n <= n + 1'd1;
	p <= m * k;
	case (n)
		0:  begin m <= band1;               k <= 18'sd1907;  end
		3:  begin low1 <= low1 + d;
		          m <= band1;               k <= 18'sd94979; end      // 1 / Q
		6:  begin m <= (32'(in) <<< 12) - low1 - d; k <= 18'sd1907; end
		9:  begin band1 <= band1 + d;
		          m <= band2;               k <= 18'sd1828;  end
		12: begin low2 <= low2 + d;
		          m <= band2;               k <= 18'sd93623; end
		15: begin m <= low1 - low2 - d;     k <= 18'sd1828;  end
		18: begin band2 <= band2 + d;
		          m <= low2 - low3;         k <= 18'sd869;   end
		21: low3 <= low3 + d;
		22: out  <= low3 >>> 12;
		default: ;
	endcase
	if (reset) begin low1 <= 0; band1 <= 0; low2 <= 0; band2 <= 0; low3 <= 0; out <= 0; end
end

endmodule
