//============================================================================
//  Chanbara, video timing
//
//  6 MHz dots (12 MHz crystal / 2), 384 per line, 272 lines: 15.625 kHz and
//  57.44 Hz. Measured on a board (its crystal is a little slow): 15.616 kHz and
//  57.41 Hz, which is 272 lines. The picture is 256 x 240, lines 8 to 247.
//  Where the sync pulses are is not known: they are centred in the border.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-255
	output reg [8:0] v = 0,    // 0-271, picture is 8-247

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] H_TOTAL = 9'd384, V_TOTAL = 9'd272;
localparam [8:0] HS_START = 9'd304, HS_LEN = 9'd32;
localparam [8:0] VS_START = 9'd258;
localparam [2:0] VS_LEN = 3'd4;

assign hblank = h[8];
assign vblank = (v < 9'd8) || (v >= 9'd248);

// Moving the sync later moves the picture earlier on the screen. A new position is taken over
// in the middle of the picture, away from both syncs, so that every pulse stays whole.
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 9'd128) begin h_pos <= h_adj; v_pos <= v_adj; end
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};
reg  [2:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) begin
		if (v == vs_start) begin
			vsync  <= 1;
			vs_cnt <= VS_LEN - 1'd1;
		end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
