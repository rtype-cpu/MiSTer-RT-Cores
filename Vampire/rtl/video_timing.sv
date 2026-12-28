//============================================================================
//  Vampire picture timing
//
//  The video board has one 60 MHz oscillator. Its dividers and PALs are not
//  documented. 60 MHz / 10 = 6 MHz dots, 384 x 262 of them, is the usual
//  arrangement of the time that fits a 15 kHz monitor: 15.625 kHz, 59.64 Hz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input            as_mame,   // simulation: 100000 dots for each picture, 60 Hz as in MAME

	input      [3:0] h_adj,     // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383, picture is 0-255
	output reg [8:0] v = 0,     // 0-261, picture is 0-223

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS_START = 9'd304, HS_LEN = 9'd28;   // 4.7 us
localparam [8:0] VS_START = 9'd238, VS_LEN = 9'd3;

assign hblank = h >= 9'd256;
assign vblank = v >= 9'd224;

wire [8:0] v_last   = as_mame ? 9'd259 : 9'd261;
// a new position counts from the first dot of a picture on, where no sync is on: no pulse is cut short
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 0) begin h_pos <= h_adj; v_pos <= v_adj; end
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};

reg  [7:0] wait_cnt = 0;
wire       hold = as_mame && (v == 9'd250) && (h == 9'd100) && (wait_cnt != 8'd160);

always @(posedge clk) if (ce_pix) begin
	wait_cnt <= hold ? wait_cnt + 1'd1 : 8'd0;
	if (!hold) begin
		if (h == 9'd383) begin
			h <= 0;
			v <= (v == v_last) ? 9'd0 : v + 1'd1;
		end
		else h <= h + 1'd1;
	end

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
