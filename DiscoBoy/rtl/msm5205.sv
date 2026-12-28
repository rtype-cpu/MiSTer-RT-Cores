//============================================================================
//  MSM5205 speech chip: 4 bit ADPCM to 12 bit
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module msm5205
(
	input                    clk,
	input                    sample,    // takes the next four bits (VCK)
	input                    hold_in,   // RESET of the chip, looked at when a sample is taken
	input              [3:0] din,
	output reg signed [11:0] out = 0
);

reg  [5:0] step = 0;                    // 0 to 48
reg [10:0] size;
always @(posedge clk) case (step)
	 0: size <= 16;   1: size <= 17;   2: size <= 19;   3: size <= 21;   4: size <= 23;   5: size <= 25;   6: size <= 28;
	 7: size <= 31;   8: size <= 34;   9: size <= 37;  10: size <= 41;  11: size <= 45;  12: size <= 50;  13: size <= 55;
	14: size <= 60;  15: size <= 66;  16: size <= 73;  17: size <= 80;  18: size <= 88;  19: size <= 97;  20: size <= 107;
	21: size <= 118; 22: size <= 130; 23: size <= 143; 24: size <= 157; 25: size <= 173; 26: size <= 190; 27: size <= 209;
	28: size <= 230; 29: size <= 253; 30: size <= 279; 31: size <= 307; 32: size <= 337; 33: size <= 371; 34: size <= 408;
	35: size <= 449; 36: size <= 494; 37: size <= 544; 38: size <= 598; 39: size <= 658; 40: size <= 724; 41: size <= 796;
	42: size <= 876; 43: size <= 963; 44: size <= 1060; 45: size <= 1166; 46: size <= 1282; 47: size <= 1411; default: size <= 1552;
endcase

wire [12:0] diff = (din[2] ? size : 11'd0) + (din[1] ? size[10:1] : 10'd0) + (din[0] ? size[10:2] : 9'd0) + size[10:3];
reg  signed [13:0] next;
reg   [6:0] nstep;
reg         s1 = 0;

always @(posedge clk) begin
	s1    <= sample;
	next  <= din[3] ? 14'(out) - $signed({1'b0, diff}) : 14'(out) + $signed({1'b0, diff});
	nstep <= din[2] ? step + {din[1:0], 1'b0} + 2'd2 : (step ? step - 1'd1 : 7'd0);
	if (s1) begin
		out  <= next > 2047 ? 12'sd2047 : next < -2048 ? -12'sd2048 : next[11:0];
		step <= nstep > 48 ? 6'd48 : nstep[5:0];
	end
	if (s1 && hold_in) begin out <= 0; step <= 0; end
end

endmodule
