//============================================================================
//  Strike Bowling video timing
//
//  Pixel clock 4.992 MHz, 320 x 262: 15.6 kHz, 59.54 Hz. These are the counts
//  of the Space Invaders board, which this board was developed from and which
//  has the same crystal. Lines 32-255 are shown, then the counter goes through
//  38 blank lines, numbered 218-255 as on that board.
//
//  All 256 dots of a line are drawn. The outer 8 on each side are hidden unless
//  wide is on: the left ones only go on with the wall, the right ones are black.
//
//  The shift registers show a character one count after it was read, so dot 0
//  of the screen memory is at h = 8. Where the board puts its sync pulses is
//  not known from a measurement or a schematic. The place here is an assumption:
//  28 blank dots before and after the horizontal pulse, the picture in the middle.
//
//  A new H or V position is taken in the middle of the picture, where no sync
//  pulse is running or can be missed.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	output           hold_point, // one clock per picture, in the blank lines after the vertical sync pulse

	input            wide,     // shows the outer 8 dots on both sides too
	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,
	output reg [7:0] v = 8'd218,
	output reg       vblank = 1,
	output           hblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_TOTAL = 9'd320, H_FIRST = 9'd8, H_LAST = 9'd263, HS_START = 9'd284, HS_LEN = 9'd24;
localparam [7:0] V_FIRST = 8'd32, V_BLANK = 8'd218, VS_START = 8'd231;

wire [8:0] edge_dots = wide ? 9'd0 : 9'd8;
assign hblank = (h < H_FIRST + edge_dots) || (h > H_LAST - edge_dots);

wire       h_end  = (h == H_TOTAL - 1'd1);
wire [8:0] h_next = h_end ? 9'd0 : h + 1'd1;

reg [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && !vblank && v == 8'd144 && h == 9'd128) {h_pos, v_pos} <= {h_adj, v_adj};

assign hold_point = ce_pix && vblank && v == 8'd250 && h == 0;

// Moving the sync later moves the picture earlier on the screen.
wire [8:0] hs_at = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [7:0] vs_at = VS_START - {{4{v_pos[3]}}, v_pos};

reg [4:0] hs_cnt = 0;
reg [1:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	h <= h_next;
	if (h_end) begin
		v <= v + 1'd1;
		if (v == 8'd255) begin
			v      <= vblank ? V_FIRST : V_BLANK;
			vblank <= ~vblank;
		end
	end

	if (h_next == hs_at) begin
		hsync  <= 1;
		hs_cnt <= HS_LEN[4:0] - 1'd1;
		if (vblank && v == vs_at) begin vsync <= 1; vs_cnt <= 2'd3; end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hsync <= 0;
end

endmodule
