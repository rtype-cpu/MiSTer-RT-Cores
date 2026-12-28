//============================================================================
//  Field Combat video timing
//
//  Pixel clock 6.656 MHz (19.968 MHz / 3). The picture is 320 x 224 on a
//  monitor turned on its side: columns 96 to 415 and lines 16 to 239.
//
//  orig = 1, the board: 448 pixels per line, 256 lines, 14.857 kHz, 58.04 Hz
//  (measured on a board: 14.849 kHz, 58.005 Hz).
//  orig = 0, for monitors that need 15 kHz or more: 425 pixels per line and 14
//  more lines in the blanking, 15.661 kHz. A picture has 114750 pixels instead
//  of 114688, so it takes the same time (58.00 Hz) and the game runs as fast.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter [8:0] HTOTAL = 9'd425, EXTRA = 9'd14)
(
	input            clk,
	input            ce_pix,
	input            orig,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps
	input      [1:0] shorter,  // 0 off, 1 and 2: the picture comes one line later from a buffer, see shorter.sv
	output reg [1:0] mode = 0, // the same, when it is taken over

	output reg [8:0] h = 0,    // picture is 96-415
	output reg [7:0] v = 8'd200, // 0-255, picture is 16-239; 255 is repeated for the additional lines
	output           line_end,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

// New settings begin after the last pixel of the second line behind the picture. No sync pulse
// and no pixel can be there, so none is cut or doubled when a setting is changed.
reg        o = 0;
reg  [3:0] ha = 0, va = 0;
reg  [8:0] extra = 0;          // additional lines that were shown
wire [8:0] total = o ? 9'd448 : HTOTAL;
wire [8:0] more  = o ? 9'd0 : EXTRA;

// Where the sync pulses sit inside the blanking is not known from the board,
// so they are placed to centre the picture.
wire [8:0] hs_start = o ? 9'd7 : 9'd19;
wire [8:0] vs_start = ((more == 0) ? 9'd9 : 9'd16) + (mode != 0);   // lines after the picture
localparam [8:0] HS_LEN = 9'd32;
localparam [8:0] VS_LEN = 9'd4;

assign line_end = ce_pix && (h == total - 1'd1);
assign hblank = (h < 9'd96) || (h >= 9'd416);
assign vblank = (v < 8'd16) || (v >= 8'd240);

// moving the sync later moves the picture earlier on the screen
wire signed [9:0] hs_raw = {1'b0, h} - {1'b0, hs_start} + {{5{ha[3]}}, ha, 1'b0};
wire        [9:0] hs_pos = hs_raw[9] ? hs_raw + {1'b0, total} :             // pixels since the start of the pulse,
	(hs_raw[8:0] >= total) ? hs_raw - {1'b0, total} : hs_raw;                // which can be in the line before
wire        [8:0] blank_line = {1'b0, v} - 9'd240 + (v[7] ? 9'd0 : 9'd256) + extra;  // lines since the end of the picture
wire        [8:0] vs_pos = blank_line - vs_start + {{5{va[3]}}, va};

always @(posedge clk) if (ce_pix) begin
	h <= line_end ? 9'd0 : h + 1'd1;
	if (line_end) begin
		if (v == 8'd255 && extra < more) extra <= extra + 1'd1;
		else v <= v + 1'd1;
		if (v == 8'd239) extra <= 0;
	end
	if (v == 8'd241 && h == 9'd420) begin o <= orig; ha <= h_adj; va <= v_adj; mode <= (shorter == 2'd3) ? 2'd2 : shorter; end

	hsync <= (hs_pos < HS_LEN);
	if (hs_pos == 0) vsync <= vblank && (vs_pos < VS_LEN);
end

endmodule
