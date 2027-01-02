//============================================================================
//  Chinese Hero: the filters behind the sample converter
//
//  From the schematic in the service manual: a low pass of 10k and 0.01 uF, joined without an
//  amplifier to a Sallen-Key stage of 10k, 10k, 0.015 uF and 3300 pF, then a second one of 10k,
//  10k, 0.022 uF and 2200 pF. Together five poles at 2584, 1775 (two) and 2288 Hz (two).
//  Here three sections at 96 kHz. All factors are times 2^20.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sample_filter
(
	input                    clk,     // 49.152 MHz
	input                    reset,
	input              [7:0] dac,
	output reg signed [16:0] out      // 160 for each step of the converter
);

// y = B (x + 2 x1 + x2) - A1 y1 - A2 y2, the first section with one pole only
function signed [21:0] factor(input [1:0] section, input [1:0] what);
	case ({section, what})
		4'b00_00: factor = 22'sd81756;   4'b00_01: factor = 22'sd885063;
		4'b01_00: factor = 22'sd3240;    4'b01_01: factor = 22'sd1913243;  4'b01_10: factor = -22'sd877627;
		4'b10_00: factor = 22'sd5581;    4'b10_01: factor = 22'sd1980523;  4'b10_10: factor = -22'sd954273;
		default:  factor = 22'sd0;
	endcase
endfunction

reg         [8:0] t = 0;              // 512 clocks for each value
wire        [1:0] n = t[6:5];         // section
reg signed [33:0] x = 0, x1[0:2], x2[0:2], y1[0:2], y2[0:2];   // 16 bits behind the point
reg signed [33:0] ma;
reg signed [21:0] mb;
reg signed [55:0] mq;
reg signed [55:0] sum;
integer i;
always @(posedge clk) mq <= ma * mb;
always @(posedge clk) begin
	t <= t + 1'd1;
	if (t[8:7] == 0 && n != 3) case (t[4:0])
		5'd0: begin
			if (n == 0) x <= {10'd0, dac, 16'd0};
			sum <= 56'sd524288;
		end
		5'd1: begin ma <= (n == 0) ? x + x1[0] : x + (x1[n] <<< 1) + x2[n]; mb <= factor(n, 2'd0); end
		5'd5: begin sum <= sum + mq; ma <= y1[n]; mb <= factor(n, 2'd1); end
		5'd9: begin sum <= sum + mq; ma <= y2[n]; mb <= factor(n, 2'd2); end
		5'd13: sum <= sum + mq;
		5'd14: begin
			x1[n] <= x;
			x2[n] <= x1[n];
			y1[n] <= sum[53:20];
			y2[n] <= y1[n];
			x     <= sum[53:20];
		end
		default: ;
	endcase
	if (t == 9'd128) out <= (x >>> 11) + (x >>> 9);     // 32 + 128
	if (reset) begin
		t <= 0;
		out <= 17'sd20480;
		for (i = 0; i < 3; i = i + 1) begin
			x1[i] <= 34'sd8388608; x2[i] <= 34'sd8388608; y1[i] <= 34'sd8388608; y2[i] <= 34'sd8388608;
		end
	end
end

endmodule
