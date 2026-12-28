//============================================================================
//  Added, not on the board: shows the number and the name of the game for some seconds
//  after the menu board has picked it. How the cabinet showed the choice is not known.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module names
(
	input             clk,
	input       [2:0] div,
	input       [7:0] x,           // of the board, the monitor is turned
	input       [7:0] y,
	input       [3:0] game,
	input             again,
	input             frame,
	input             on,
	input      [23:0] pic,
	output     [23:0] rgb
);

`include "names_rom.vh"

localparam [7:0] TIME = 8'd210;    // pictures

reg   [7:0] t = 0;
always @(posedge clk) begin
	if (again) t <= TIME;
	else if (frame && t != 0) t <= t - 1'd1;
end

// upright: across is y - 16, down is 255 - x. The box is 28 letters by 4 lines in the middle
wire  [7:0] ax = y - 8'd16;
wire  [7:0] dn = ~x;
wire        box = (dn[7:5] == 3'd3) && on && (t != 0);
reg   [4:0] ch;
reg   [4:0] dt;
reg         q_box, q_dot, o_box, o_dot;
wire  [2:0] cx = ax[2:0] - 3'd1;
always @(posedge clk) begin
	if (div == 3'd1) ch <= letter({game, dn[4], ax[7:3]});
	if (div == 3'd2) dt <= (dn[4:3] == 2'd1 || dn[4:3] == 2'd2) ? dots({ch, dn[2:0]}) : 5'd0;
	if (div == 3'd5) begin q_box <= box; q_dot <= (cx < 3'd5) && dt[3'd4 - cx]; end
	if (~div[0]) begin o_box <= q_box; o_dot <= q_dot; end
end
assign rgb = !o_box ? pic : o_dot ? 24'hFFFFFF : 24'h000000;

endmodule
