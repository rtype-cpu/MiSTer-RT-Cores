//============================================================================
//  Safari Rally video timing
//
//  Pixel clock 5.5 MHz, 352 pixels per line, 256 lines: 15.625 kHz, 61.04 Hz,
//  256 x 208 visible. No drawing of this board is known. The numbers are those
//  of Phoenix, which followed it, with the same 11 MHz crystal and picture size.
//  Where the syncs start is not known: they are put in the middle of the blank
//  part, 32 pixels (5.8 us) and 8 lines long.
//
//  H_TOTAL and HS_START can be changed for the comparison with MAME, which has
//  a picture without blank columns.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter H_TOTAL = 352, HS_START = 292)
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-255 is the picture
	output reg [7:0] v = 0,    // 0-207 is the picture

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

assign hblank = (h > 9'd255);
assign vblank = (v > 8'd207);

wire       h_end  = (h == H_TOTAL - 1);
wire [8:0] h_next = h_end ? 9'd0 : h + 1'd1;

// Moving the sync later moves the picture earlier on the screen. A new position
// is reached in steps of one per picture, taken at the start of the blank lines,
// where no sync is near: so no pulse is left out, cut or doubled, and a monitor
// sees one line that is 2 pixels, or one picture that is 1 line, longer or shorter.
reg signed [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h_end && v == 8'd207) begin
	if      ($signed(h_adj) > h_pos) h_pos <= h_pos + 4'sd1;
	else if ($signed(h_adj) < h_pos) h_pos <= h_pos - 4'sd1;
	if      ($signed(v_adj) > v_pos) v_pos <= v_pos + 4'sd1;
	else if ($signed(v_adj) < v_pos) v_pos <= v_pos - 4'sd1;
end

wire [8:0] hs_at = HS_START[8:0] - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [7:0] vs_at = 8'd228 - {{4{v_pos[3]}}, v_pos};

reg [5:0] hs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	h <= h_next;
	if (h_end) v <= v + 1'd1;

	if (h_next == hs_at) begin
		hsync  <= 1;
		hs_cnt <= 6'd31;
		// the screen sync changes with the start of a line sync
		if (v == vs_at)        vsync <= 1;
		if (v == vs_at + 8'd8) vsync <= 0;
	end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hsync <= 0;
end

initial begin hsync = 0; vsync = 0; end

endmodule
