//============================================================================
//  Joysticks, coins and DIP switches as the Equites boards read them
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             frame,          // one pulse for each picture
	input       [1:0] kind,           // 0 Equites, 1 Bull Fighter / Koukou Yakyuu, 2 Gekisou
	input      [11:0] joy1, joy2,     // right, left, down, up, 3 buttons, start 1, start 2, coin, service, pause
	input       [5:0] dip,
	input             test_mode,      // hold both coins while the game starts

	output     [15:0] in0,
	output      [7:0] in1,
	output reg        paused
);

function [6:0] stick(input [11:0] j);
	stick = {j[6], j[5], j[4], j[1], j[0], j[2], j[3]};
endfunction

wire start1 = joy1[7];
wire start2 = joy1[8] | joy2[7] | joy2[8];
assign in0 = {start2, stick(joy2), start1, stick(joy1)};

// The boards enter their test when both coin switches are closed at the start.
reg [7:0] hold;
always @(posedge clk) begin
	if (reset) hold <= test_mode ? 8'd200 : 8'd0;
	else if (frame && hold != 0) hold <= hold - 1'd1;
end
wire test    = (hold != 0);
wire coin1   = joy1[9] | test;
wire coin2   = joy2[9] | test;
wire service = joy1[10] | joy2[10];

assign in1 = (kind == 0) ? {dip, coin2, coin1}
           : (kind == 1) ? {dip[5], dip[3], dip[2], dip[4], dip[1], dip[0], coin2, coin1}
           :               {5'd0, service, coin2, coin1};

reg pause_l;
always @(posedge clk) begin
	pause_l <= joy1[11] | joy2[11];
	if ((joy1[11] | joy2[11]) & ~pause_l) paused <= ~paused;
	if (reset) paused <= 0;
end

endmodule
