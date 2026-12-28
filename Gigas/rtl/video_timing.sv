//============================================================================
//  Gigas / Free Kick video timing
//
//  384 pixels per line and 263 lines, measured on a board: 256 pixels picture,
//  48 border, 32 sync, 48 border; lines 16-239 picture, 16 border, 7 sync,
//  16 border. With a 6 MHz pixel clock (12 MHz crystal) that is 15.625 kHz and
//  59.4 Hz, with 6.144 MHz (18.432 MHz crystal) 16.0 kHz and 60.8 Hz.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-255
	output reg [8:0] v = 0,    // 0-262, picture is 16-239

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] H_TOTAL  = 9'd384;
localparam [8:0] V_TOTAL  = 9'd263;
localparam [8:0] HS_START = 9'd304;
localparam [8:0] HS_LEN   = 9'd32;
localparam [8:0] VS_START = 9'd256;
localparam [2:0] VS_LEN   = 3'd7;

assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// moving the sync later moves the picture earlier on the screen
reg  [3:0] ha = 0, va = 0;   // taken over in the middle of the picture, so that no sync is cut or doubled
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_raw   = VS_START - {{5{va[3]}}, va};
wire [8:0] vs_start = (vs_raw >= V_TOTAL) ? vs_raw - V_TOTAL : vs_raw;
reg  [2:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;
	if (v == 9'd128 && h == 0) {ha, va} <= {h_adj, v_adj};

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
