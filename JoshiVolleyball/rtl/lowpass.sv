//============================================================================
//  Low pass of the recorded sounds: Butterworth, 6th order, 3.6 kHz at 46875
//  samples a second. Fitted to the sound of a real board: ROM and recording
//  agree up to 2.8 kHz, and 0.83, 0.54, 0.26 and 0.05 are left at 3.1, 3.7,
//  4.5 and 5.5 kHz. MUSIC: 2nd order, 3.3 kHz, for the sound chips, fitted to
//  the same recording with less certainty.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module lowpass #(parameter MUSIC = 0)
(
	input                    clk,
	input                    rst,
	input                    ce,          // 46875 Hz
	input      signed [15:0] x,
	output reg signed [15:0] y
);

// y0 = b (x0 + 2 x1 + x2) - a1 y1 - a2 y2 for each of three stages; b is 2^-20, a1 and a2 are 2^-16
reg signed [18:0] b, a1, a2;
reg         [1:0] stage = 3;
reg         [2:0] step = 0;
always @(*) if (MUSIC) begin b = 19'sd38736; a1 = -19'sd90933; a2 = 19'sd35081; end
else case (stage)
	2'd0:    begin b = 19'sd41337; a1 = -19'sd80171; a2 = 19'sd24969; end
	2'd1:    begin b = 19'sd45075; a1 = -19'sd87421; a2 = 19'sd33154; end
	default:  begin b = 19'sd53447; a1 = -19'sd103656; a2 = 19'sd51482; end
endcase

reg  signed [25:0] x1[0:2], x2[0:2], y1[0:2], y2[0:2], in;
reg  signed [27:0] m;
reg  signed [18:0] k;
reg  signed [46:0] p, acc;
wire signed [46:0] sum = acc + (1 <<< 15);
integer i;
initial for (i = 0; i < 3; i = i + 1) begin x1[i] = 0; x2[i] = 0; y1[i] = 0; y2[i] = 0; end
always @(posedge clk) begin
	p <= m * k;
	if (ce) begin stage <= 0; step <= 0; in <= {{2{x[15]}}, x, 8'd0}; end
	else if (stage != 3) begin
		step <= step + 1'd1;
		case (step)
			0: begin m <= in + (x1[stage] <<< 1) + x2[stage]; k <= b; end
			1: begin m <= y1[stage]; k <= -a1; end
			2: begin m <= y2[stage]; k <= -a2; acc <= p >>> 4; end
			3: acc <= acc + p;
			4: acc <= acc + p;
			5: begin
				x2[stage] <= x1[stage]; x1[stage] <= in; y2[stage] <= y1[stage]; y1[stage] <= sum[41:16];
				in <= sum[41:16]; step <= 0; stage <= stage + 1'd1;
				if (stage == 2 || MUSIC) begin y <= sum[39:24]; stage <= 3; end
			end
		endcase
	end
	if (rst) begin stage <= 3; y <= 0; in <= 0; for (i = 0; i < 3; i = i + 1) begin x1[i] <= 0; x2[i] <= 0; y1[i] <= 0; y2[i] <= 0; end end
end

endmodule
