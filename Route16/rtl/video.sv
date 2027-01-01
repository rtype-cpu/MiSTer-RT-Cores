//============================================================================
//  Picture of the TVX board
//
//  From the Stratovox schematics, sheets LS-CPU 3 and 4 and LS-GAME 2: the
//  counters AV0-AV14 count 80 bytes of 4 dots for a line and 260 lines. The two
//  bitmaps go through one colour PROM each, and the two colours are ORed.
//
//  The board shows address 0 at the top left when VIDEO I/II is 1. The programs
//  write 0 for an upright picture, so the monitor is turned clockwise. MAME
//  draws the same picture turned by 180 degrees and says ROT270.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// With VIDEO I/II at 0 the picture stands upright on a monitor turned clockwise, from the
// Stratovox schematics; this differs from MAME.
module video
(
	input             clk,
	input             ce_pix,         // 5 MHz
	input             start,          // sets the counters where MAME starts
	input             route16,        // colour wiring of Route 16, else that of Stratovox

	input       [3:0] h_adj,          // -8 to 7, moves the picture
	input       [3:0] v_adj,          // 0-12: 0, 1, 2, 3, 4, -8 ... -1. More than 4 would put the sync into the picture
	input       [1:0] shorter,        // see shorter.sv: the picture comes a line later, so the picture sync too
	output reg  [1:0] shorter_now = 0,
	input       [4:0] pal0, pal1,
	input             video_i_ii,     // OUT1 bit 5

	output reg  [8:0] h = 0,          // 0-319, picture 0-255
	output reg  [8:0] v = 0,          // 0-259

	output     [13:0] vaddr,
	input       [7:0] vdata0, vdata1,
	output      [7:0] paddr0, paddr1,
	input       [2:0] pdata0, pdata1,

	output reg  [2:0] rgb,            // bit 0 red, 1 green, 2 blue
	output reg        hblank, vblank, hsync, vsync
);

localparam [8:0] HS_START = 9'd276, HS_LEN = 9'd24;   // the board has only 8 dots
localparam [8:0] VS_START = 9'd252, VS_LEN = 9'd4;

always @(posedge clk) begin
	if (ce_pix) begin
		if (h == 9'd319) begin h <= 0; v <= (v == 9'd259) ? 9'd0 : v + 1'd1; end
		else h <= h + 1'd1;
	end
	if (start) begin h <= 0; v <= 9'd248; end
end

// A new position is taken over in the middle of the picture, so that no sync pulse is cut
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && h == 9'd319 && v == 9'd99) begin ha <= h_adj; va <= v_adj; shorter_now <= shorter; end

wire inv = ~video_i_ii;
assign vaddr = {v[7:0], h[7:2]} ^ {14{inv}};
wire [1:0] dot = h[1:0] ^ {2{inv}};
wire [3:0] d0h = vdata0[7:4] >> dot, d0l = vdata0[3:0] >> dot;
wire [3:0] d1h = vdata1[7:4] >> dot, d1l = vdata1[3:0] >> dot;
wire [1:0] c0  = {d0h[0], d0l[0]};
wire [1:0] c1  = {d1h[0], d1l[0]};

// Address bit 7 of a colour PROM gives black. Stratovox: a dot of the first
// bitmap hides the second one. Route 16: palette bit 1 switches a bitmap off.
assign paddr0 = {route16 & pal0[1], pal0, c0};
assign paddr1 = {route16 ? pal1[1] : |c0, pal1, c1};

wire [8:0] hs = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vn = ((va > 4'd4) ? VS_START + 4'd13 - va : VS_START - va) + 9'(shorter_now != 0);
wire [8:0] vs = (vn >= 9'd260) ? vn - 9'd260 : vn;
wire [8:0] vl = (v >= vs) ? v - vs : v + 9'd260 - vs;     // lines since the start of the sync

// vaddr -> 1 clock -> vdata, 1 clock -> pdata, then the next ce_pix takes it
always @(posedge clk) if (ce_pix) begin
	rgb    <= pdata0 | pdata1;
	hblank <= h >= 9'd256;
	vblank <= v < 9'd8 || v >= 9'd248;
	hsync  <= h >= hs && h < hs + HS_LEN;
	if (h == hs) vsync <= vl < VS_LEN;
end

endmodule
