//============================================================================
//  Gun Dealer video timing
//
//  Pixel clock 6 MHz, 384 pixels per line, 278 lines: 15.625 kHz, 56.205 Hz.
//  The picture is 256 x 224 on a monitor turned on its side.
//
//  On the board a line PROM (82S129) and a frame PROM (82S135) make all this.
//  They were never read from the first board, but its graphics chips are the
//  NMK-901, 902 and 903, and every other board with these chips and a 6 MHz
//  pixel clock has the same line PROM, sync and blanking. The interrupts are
//  different for each game: here they come from the frame PROM of the second
//  board (82S129 at 7E), which runs the same program and was read:
//    addresses 75-FF are used, one for two lines, address 80 is line 0
//    bit 3 low: an interrupt starts at the next address (90, D7 and F9)
//    bits 1-0:  which one, 1 = RST 08 at lines 32 and 174, 2 = RST 10 at 242
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter AS_MAME = 0)    // simulation: 60 Hz, 256 lines, interrupts at 0, 120, 240
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,          // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,          // signed, 1 line steps

	output reg [8:0] h = 0,          // 0-383, picture is 92-347
	output reg [8:0] v = 9'd200,     // 0-277, picture is 16-239
	output           line_end,
	output           irq_timer,      // one clock
	output           irq_frame,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] LINES    = AS_MAME ? 9'd256 : 9'd278;
localparam [8:0] VS_START = 9'd264;
localparam [8:0] VS_LEN   = 9'd6;
localparam [8:0] HS_LEN   = 9'd32;

// 100000 pixel clocks for a frame in MAME: lines of 390 and 391
wire       longer = (v[2:0] == 3'd1) | (v[2:0] == 3'd3) | (v[2:0] == 3'd4) | (v[2:0] == 3'd6) | (v[2:0] == 3'd7);
wire [8:0] h_last = AS_MAME ? (longer ? 9'd390 : 9'd389) : 9'd383;

assign line_end = ce_pix && (h == h_last);
assign hblank = (h < 9'd92) || (h >= 9'd348);
assign vblank = (v < 9'd16) || (v >= 9'd240);

assign irq_timer = line_end && (AS_MAME ? (v == 9'd255 || v == 9'd119) : (v == 9'd31 || v == 9'd173));
assign irq_frame = line_end && (v == (AS_MAME ? 9'd239 : 9'd241));

// Moving the sync later moves the picture earlier on the screen. A new value is only taken in the middle of the
// picture, far away from both syncs, so no sync is cut, doubled or left out while the position is being changed.
reg signed [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && v == 9'd128 && h == 9'd200) begin ha <= h_adj; va <= v_adj; end

wire signed [9:0] hs_raw = {1'b0, h} + {{5{ha[3]}}, ha, 1'b0};
wire        [9:0] hs_pos = hs_raw[9] ? hs_raw + 10'd384 : (hs_raw >= 10'sd384) ? hs_raw - 10'd384 : hs_raw;
wire        [8:0] vs_pos = v - VS_START + {{5{va[3]}}, va};

always @(posedge clk) if (ce_pix) begin
	h <= line_end ? 9'd0 : h + 1'd1;
	if (line_end) v <= (v == LINES - 1'd1) ? 9'd0 : v + 1'd1;

	hsync <= (hs_pos < HS_LEN);
	if (hs_pos == 0) vsync <= (vs_pos < VS_LEN);
end

endmodule
