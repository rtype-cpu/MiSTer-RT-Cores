//============================================================================
//  Epos Tristar video timing, from sheet 3 of the Tristar 8000 schematic
//
//  Pixel clock is crystal / 2 (5.5 MHz), 352 pixels per line, 258 lines:
//  15.625 kHz, 60.56 Hz. The picture is 272 x 236 on a monitor on its side.
//
//  Counts of the board's own counters (U91/U90/U61 and U89/U96/U95):
//    line    36-307 picture, 336-351 sync, back to 0 at 352
//    screen  16-251 picture, 256-257 sync and interrupt, back to 0 at 258
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,
	output reg [8:0] v = 0,

	output           hblank,
	output           vblank,
	output           v256,     // the board's vertical sync
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_TOTAL = 9'd352, H_FIRST = 9'd36, H_LAST = 9'd307, HS_START = 9'd336, HS_LEN = 9'd16;
localparam [8:0] V_TOTAL = 9'd258, V_FIRST = 9'd16, V_LAST = 9'd251, VS_START = 9'd256;

assign hblank = (h < H_FIRST) || (h > H_LAST);
assign vblank = (v < V_FIRST) || (v > V_LAST);
assign v256   = v[8];

// Moving the sync later moves the picture earlier on the screen. The places
// wrap round the end of the line and of the screen.
//
// A new position is taken over once per screen, above the picture and after the
// lowest place of the sync, so that no sync pulse is cut short or lost.
reg [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && v == 9'd12 && h == 9'd160) begin h_pos <= h_adj; v_pos <= v_adj; end

wire signed [9:0] hs_raw = $signed({1'b0, HS_START}) - $signed({{5{h_pos[3]}}, h_pos, 1'b0});
wire signed [9:0] vs_raw = $signed({1'b0, VS_START}) - $signed({{6{v_pos[3]}}, v_pos});
wire [9:0] hs_at = (hs_raw >= $signed({1'b0, H_TOTAL})) ? hs_raw - H_TOTAL : hs_raw;
wire [9:0] vs_at = (vs_raw >= $signed({1'b0, V_TOTAL})) ? vs_raw - V_TOTAL : vs_raw;

wire h_end = (h == H_TOTAL - 1'd1);
wire [8:0] h_next = h_end ? 9'd0 : h + 1'd1;
wire [8:0] v_next = !h_end ? v : (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;

reg [4:0] hs_cnt = 0;
reg [9:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	h <= h_next;
	v <= v_next;

	if ({1'b0, h_next} == hs_at) begin hsync <= 1; hs_cnt <= HS_LEN[4:0] - 1'd1; end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hsync <= 0;

	// two lines long
	if (h_next == 0 && {1'b0, v_next} == vs_at) begin vsync <= 1; vs_cnt <= {H_TOTAL, 1'b0} - 10'd1; end
	else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
	else vsync <= 0;
end

endmodule
