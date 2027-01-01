//============================================================================
//  Birdie King video timing
//
//  Pixel clock 6 MHz, 384 pixels per line, 264 lines: 15.625 kHz, 59.19 Hz.
//  Counter values as on the board: V counts 248 to 511. The picture is 8
//  pixels later than the counter, so it is seen at H 8-263 and V 272-495.
//
//  MAME_TIMING is for the simulation only: 400 x 250, the 60 Hz of MAME.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The picture rate is 59.19 Hz, from the schematics of Birdie King II; this differs from MAME,
// which has 60 Hz.
module video_timing #(parameter MAME_TIMING = 0)
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,       // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,       // signed, 1 line steps

	output reg [8:0] h = 0,
	output reg [8:0] v = V_FIRST,

	output           visible,
	output           line_end,    // last pixel of a visible line
	output           vblank_start,
	output           pause_point, // one pixel in the vertical blanking, away from both syncs
	output reg       hblank = 1,  // these four are one pixel late, like the colours
	output reg       vblank = 1,
	output reg       hsync  = 0,
	output reg       vsync  = 0
);

localparam [8:0] H_TOTAL = MAME_TIMING ? 9'd400 : 9'd384;
localparam [8:0] V_FIRST = MAME_TIMING ? 9'd262 : 9'd248;
localparam [8:0] V_STEP  = 9'd368;

wire h_vis = (h >= 9'd8)   && (h < 9'd264);
wire v_vis = (v >= 9'd272) && (v < 9'd496);

assign visible      = h_vis & v_vis;
assign line_end     = (h == 9'd263) & v_vis;
assign vblank_start = (h == V_STEP) && (v == 9'd495);
assign pause_point  = (h == 9'd128) && (v == 9'd271);

// A new position is taken over in the picture, away from both syncs, by one step
// per picture. So one line gets 2 pixels and one picture 1 line longer or shorter.
reg signed [3:0] h_now = 0, v_now = 0;
always @(posedge clk) if (ce_pix && h == 9'd128 && v == 9'd384) begin
	if (h_now != $signed(h_adj)) h_now <= ($signed(h_adj) > h_now) ? h_now + 4'sd1 : h_now - 4'sd1;
	if (v_now != $signed(v_adj)) v_now <= ($signed(v_adj) > v_now) ? v_now + 4'sd1 : v_now - 4'sd1;
end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = 9'd304 - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_start = V_FIRST + 9'd8 - {{5{v_now[3]}}, v_now};    // see below

always @(posedge clk) if (ce_pix) begin
	h <= (h == H_TOTAL - 1'd1) ? 9'd0 : h + 1'd1;
	if (h == V_STEP) v <= (v == 9'd511) ? V_FIRST : v + 1'd1;

	hblank <= ~h_vis;
	vblank <= ~v_vis;
	hsync  <= (h >= hs_start) && (h < hs_start + 9'd32);
	// lines counted from V_FIRST - 8, so that the pulse can move both ways
	if (h == hs_start) vsync <= (v_pos >= vs_start) && (v_pos < vs_start + 9'd8);
end

// V 248-255 is the sync on the board. Lines 496-511 are placed before it.
wire [9:0] v_pos = (v >= 9'd496) ? {1'b0, v} - 10'd512 + V_FIRST + 10'd8 : {1'b0, v} + 10'd8;

endmodule
