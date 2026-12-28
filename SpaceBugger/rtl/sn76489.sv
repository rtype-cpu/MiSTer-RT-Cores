//============================================================================
//  SN76489 sound chip: three tones and noise (15 bit shift register, taps 0 and 1)
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sn76489
(
	input             clk,
	input             ce,        // chip clock / 16
	input             reset,
	input             wr,
	input       [7:0] din,
	output reg [14:0] out        // 0 to 32764
);

reg [9:0] tone[0:2];
reg [3:0] att[0:3];
reg [2:0] ctl;
reg [2:0] sel;                  // register of the last first-byte

reg [10:0] cnt[0:3];
reg  [2:0] sq;
reg [14:0] lfsr;
reg        nz;                  // noise output: a new noise setting shows from the next shift on

function [10:0] per(input [9:0] t);
	per = t ? {1'b0, t} : 11'd1024;
endfunction
wire [10:0] nper = (ctl[1:0] == 2'd3) ? {tone[2], 1'b0} : (11'd32 << ctl[1:0]);
wire  [2:0] r    = din[7] ? din[6:4] : sel;

integer i;
always @(posedge clk) begin
	if (ce) begin
		for (i = 0; i < 3; i = i + 1)
			if (cnt[i] <= 1) begin cnt[i] <= per(tone[i]); sq[i] <= ~sq[i]; end
			else cnt[i] <= cnt[i] - 1'd1;
		if (cnt[3] <= 1) begin
			cnt[3] <= nper;
			nz   <= lfsr[1];
			lfsr <= {lfsr[0] ^ (lfsr[1] & ctl[2]), lfsr[14:1]};
		end
		else cnt[3] <= cnt[3] - 1'd1;
	end

	if (wr) begin
		if (din[7]) sel <= din[6:4];
		if (r[0]) att[r[2:1]] <= din[3:0];
		else if (r == 6) begin ctl <= din[2:0]; lfsr <= 15'h4000; end
		else if (din[7]) tone[r[2:1]][3:0] <= din[3:0];
		else             tone[r[2:1]][9:4] <= din[5:0];
	end

	if (reset) begin
		for (i = 0; i < 3; i = i + 1) tone[i] <= 0;
		for (i = 0; i < 4; i = i + 1) begin att[i] <= 4'd15; cnt[i] <= 0; end
		ctl <= 0; sel <= 0; sq <= 0; lfsr <= 15'h4000; nz <= 0;
	end
end

// 2 dB for each step
function [12:0] vol(input [3:0] a);
	case (a)
		 0: vol = 13'd8191;  1: vol = 13'd6506;  2: vol = 13'd5168;  3: vol = 13'd4105;
		 4: vol = 13'd3261;  5: vol = 13'd2590;  6: vol = 13'd2057;  7: vol = 13'd1634;
		 8: vol = 13'd1298;  9: vol = 13'd1031; 10: vol = 13'd819;  11: vol = 13'd650;
		12: vol = 13'd516;  13: vol = 13'd410;  14: vol = 13'd326;  15: vol = 13'd0;
	endcase
endfunction

// one after the other, after each step
reg  [2:0] n = 0;
reg [14:0] sum = 0;
wire [3:0] on = {nz, sq};
always @(posedge clk) begin
	if (ce) begin n <= 3'd4; sum <= 0; end
	else if (n) begin
		n   <= n - 1'd1;
		if (on[n - 3'd1]) sum <= sum + vol(att[n - 3'd1]);
	end
	else out <= sum;
end

endmodule
