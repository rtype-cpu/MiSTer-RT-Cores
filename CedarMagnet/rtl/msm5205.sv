//
// MSM5205 with the sample clock from outside. step: one clock, takes the next nibble.
//
module msm5205
(
	input                    clk, reset, step,
	input              [3:0] din,
	output reg signed [11:0] sound
);
reg  [5:0] idx;
reg [10:0] ss;
always @* case (idx)
	 0: ss = 16;    1: ss = 17;    2: ss = 19;    3: ss = 21;    4: ss = 23;    5: ss = 25;    6: ss = 28;
	 7: ss = 31;    8: ss = 34;    9: ss = 37;   10: ss = 41;   11: ss = 45;   12: ss = 50;   13: ss = 55;
	14: ss = 60;   15: ss = 66;   16: ss = 73;   17: ss = 80;   18: ss = 88;   19: ss = 97;   20: ss = 107;
	21: ss = 118;  22: ss = 130;  23: ss = 143;  24: ss = 157;  25: ss = 173;  26: ss = 190;  27: ss = 209;
	28: ss = 230;  29: ss = 253;  30: ss = 279;  31: ss = 307;  32: ss = 337;  33: ss = 371;  34: ss = 408;
	35: ss = 449;  36: ss = 494;  37: ss = 544;  38: ss = 598;  39: ss = 658;  40: ss = 724;  41: ss = 796;
	42: ss = 876;  43: ss = 963;  44: ss = 1060; 45: ss = 1166; 46: ss = 1282; 47: ss = 1411; default: ss = 1552;
endcase

wire [12:0] diff = (din[2] ? {2'd0, ss} : 13'd0) + (din[1] ? {3'd0, ss[10:1]} : 13'd0) + (din[0] ? {4'd0, ss[10:2]} : 13'd0) + {5'd0, ss[10:3]};
wire signed [14:0] sum = din[3] ? 15'(sound) - $signed({2'b00, diff}) : 15'(sound) + $signed({2'b00, diff});
wire signed [7:0] idx_n = $signed({2'b00, idx}) + (din[2] ? $signed({4'd0, din[1:0], 1'b0}) + 8'sd2 : -8'sd1);

always @(posedge clk) begin
	if (step) begin
		if (reset) begin sound <= 0; idx <= 0; end
		else begin
			sound <= sum > 15'sd2047 ? 12'sd2047 : sum < -15'sd2048 ? -12'sd2048 : sum[11:0];
			idx <= idx_n < 0 ? 6'd0 : idx_n > 8'sd48 ? 6'd48 : idx_n[5:0];
		end
	end
end
initial begin sound = 0; idx = 0; end
endmodule
