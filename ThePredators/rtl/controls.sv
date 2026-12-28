//============================================================================
//  The Predators: controllers to the 49-position sticks and buttons
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input      [12:0] joy0, joy1, joy2, joy3,   // right, left, down, up, fire, pod, thrust, coin left, centre, right, slam, advance, pause
	input      [15:0] ana0, ana1, ana2, ana3,   // {Y, X}, signed, up and left are negative
	input       [1:0] view,
	input             follow,       // controller 1 has the station that is shown, and that one's controller has Hawk
	output     [31:0] stick,
	output     [31:0] btn,
	output reg        advance,
	output reg        pause
);

wire [12:0] j[0:3];
wire [15:0] an[0:3];
assign j[0] = joy0; assign j[1] = joy1; assign j[2] = joy2; assign j[3] = joy3;
assign an[0] = ana0; assign an[1] = ana1; assign an[2] = ana2; assign an[3] = ana3;

// position 0-6 (3 = centre) to the code of the stick
function [3:0] code(input lo, input hi, input signed [7:0] v);
	if (lo & ~hi)       code = 4'h0;
	else if (hi & ~lo)  code = 4'h8;
	else if (v < -8'sd90) code = 4'h0;
	else if (v < -8'sd54) code = 4'h1;
	else if (v < -8'sd18) code = 4'h2;
	else if (v <= 8'sd18) code = 4'h7;
	else if (v <= 8'sd54) code = 4'hD;
	else if (v <= 8'sd90) code = 4'h9;
	else                  code = 4'h8;
endfunction

genvar s;
generate for (s = 0; s < 4; s = s + 1) begin : st
	wire [1:0] n = !follow ? s[1:0] : view == s[1:0] ? 2'd0 : s == 0 ? view : s[1:0];
	reg [7:0] k, b;
	wire signed [7:0] y = an[n][15:8];
	always @(posedge clk) begin
		k <= {code(j[n][2], j[n][3], y == -8'sd128 ? 8'sd127 : -y), code(j[n][1], j[n][0], an[n][7:0])};
		b <= {j[n][10], j[n][7], j[n][8], j[n][9], 1'b0, j[n][6], j[n][5], j[n][4]};
	end
	assign stick[s*8 +: 8] = k;
	assign btn[s*8 +: 8]   = b;
end endgenerate

always @(posedge clk) begin
	advance <= joy0[11] | joy1[11] | joy2[11] | joy3[11];
	pause   <= joy0[12] | joy1[12] | joy2[12] | joy3[12];
end

endmodule
