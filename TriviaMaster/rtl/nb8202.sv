//============================================================================
//  Jaleco NB-8202 video board (Naughty Boy), as used by Trivia Master
//
//  384 dots by 256 lines at 6 MHz: 15.625 kHz, 61.04 Hz; 288 x 224 are visible.
//  Two layers of 8 x 8 characters. The 32 columns in the middle scroll in a
//  map of 64 x 28; two columns on each side stand still and come from 700-76F.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module nb8202
(
	input             clk,
	input             ce_pix,
	input             as_mame,     // simulation: 1696 dots longer, times as in MAME

	input             char_wr, prom_wr,
	input      [13:0] rom_addr,    // lower layer 0000 1000, upper layer 2000 3000; colours 000 IC63, 100 IC64
	input       [7:0] rom_data,

	input      [10:0] cpu_a,
	input       [7:0] cpu_do,
	input             fg_wr, bg_wr,
	output      [7:0] fg_q, bg_q,

	input             flip,
	input       [1:0] pal,         // bit 1 is also the upper half of the characters
	input       [7:0] scroll,
	output            vc,          // low between two pictures, as the processor sees it
	output            ram_free,    // the processor may use the character RAM
	output            frame,       // vc goes up
	output            tone_clk,    // every second line, one clk long

	output reg [23:0] rgb,
	output reg        hblank = 1, vblank = 1, hsync = 0, vsync = 0,
	input       [3:0] h_adj, v_adj
);

reg [11:0] h = 0;
reg  [7:0] v = 0;
wire       last = h == (as_mame && v == 223 ? 12'd2079 : 12'd383);
always @(posedge clk) if (ce_pix) begin
	h <= last ? 12'd0 : h + 1'd1;
	if (last) v <= v + 1'd1;
end

// The line counter of the board steps 16 dots after the right edge. From there
// on the processor has the character RAM for 64 dots, and all the time between
// two pictures.
wire [7:0] vb   = v + (h >= 304);
reg [14:0] mame = 0;                                 // MAME: 2500 us from the end of the picture
always @(posedge clk) if (ce_pix) mame <= v == 223 && last ? 15'd15000 : mame - (mame != 0);
assign vc       = as_mame ? mame == 0 : vb < 224;
assign ram_free = as_mame | vb >= 224 | (h >= 304 && h < 368);
assign frame    = v == 255 && h == 303;
assign tone_clk = ce_pix && h == 303 && ~v[0];

////////////////////   place in the maps   ////////////////////

wire [8:0] x  = flip ? 9'd287 - h[8:0] : h[8:0];
wire [7:0] y  = flip ? 8'd223 - v : v;
wire       side = x < 16 || x >= 272;
wire [8:0] xs = x - 9'd16 + scroll;
wire [1:0] xe = x[4:3] + 2'd2;                       // columns 0 1 34 35 are 2 3 0 1
wire [10:0] map = side ? {4'b1110, y[7:3], xe[1:0]} : {y[7:3], xs[8:3]};

wire [7:0] fg_code, bg_code;
reg [10:0] map1;
reg  [2:0] x1, y1;
always @(posedge clk) if (ce_pix) begin
	map1 <= map;
	x1   <= side ? x[2:0] : xs[2:0];
	y1   <= y[2:0];
end

dpram2 #(11, 8) fg(.clk(clk), .a_addr(cpu_a), .a_din(cpu_do), .a_we(fg_wr), .a_dout(fg_q), .b_addr(map1), .b_din(8'd0), .b_we(1'b0), .b_dout(fg_code));
dpram2 #(11, 8) bg(.clk(clk), .a_addr(cpu_a), .a_din(cpu_do), .a_we(bg_wr), .a_dout(bg_q), .b_addr(map1), .b_din(8'd0), .b_we(1'b0), .b_dout(bg_code));

////////////////////   characters   ////////////////////

reg [11:0] fg_a, bg_a;
reg  [2:0] fg_c, bg_c, x2;
reg  [1:0] pal2;
always @(posedge clk) if (ce_pix) begin
	fg_a <= {pal[1], fg_code, y1};
	bg_a <= {pal[1], bg_code, y1};
	fg_c <= fg_code[7:5];
	bg_c <= bg_code[7:5];
	x2   <= x1;
	pal2 <= pal;
end

wire [7:0] bg0, bg1, fg0, fg1;
dpram #(12, 8) rom44(.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(char_wr && rom_addr[13:12] == 0), .a_dout(), .b_addr(bg_a), .b_dout(bg0));
dpram #(12, 8) rom46(.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(char_wr && rom_addr[13:12] == 1), .a_dout(), .b_addr(bg_a), .b_dout(bg1));
dpram #(12, 8) rom48(.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(char_wr && rom_addr[13:12] == 2), .a_dout(), .b_addr(fg_a), .b_dout(fg0));
dpram #(12, 8) rom50(.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(char_wr && rom_addr[13:12] == 3), .a_dout(), .b_addr(fg_a), .b_dout(fg1));

////////////////////   colours   ////////////////////

wire [1:0] fg_p = {fg1[x2], fg0[x2]};
wire [1:0] bg_p = {bg1[x2], bg0[x2]};
wire       top  = fg_p != 0;
reg  [7:0] col;
always @(posedge clk) if (ce_pix) col <= {pal2, top, top ? fg_p : bg_p, top ? fg_c : bg_c};

wire [3:0] lo_q, hi_q;                               // red, blue, green
dpram #(8, 4) lo_rom(.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr & ~rom_addr[8]), .a_dout(), .b_addr(col), .b_dout(lo_q));
dpram #(8, 4) hi_rom(.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr &  rom_addr[8]), .a_dout(), .b_addr(col), .b_dout(hi_q));

// IC64 drives the output (150 ohm up, 270 ohm down), IC63 pulls it down through 270 ohm
function [7:0] level(input hi, lo);
	level = !hi ? 8'd0 : lo ? 8'd255 : 8'd196;
endfunction

////////////////////   blanking and sync, as late as the dots   ////////////////////

// The board makes its sync from dot 336 to 351. That is short, so it is made
// 4.7 us long here with the same middle. Lines 232 to 235 as on the board.
// A new position is taken over between two pulses.
reg [11:0] hs = 12'd330;
reg  [7:0] vs = 8'd232;
always @(posedge clk) if (ce_pix && h == 0 && v == 0) begin
	hs <= 12'd330 + {{8{h_adj[3]}}, h_adj};
	vs <= 8'd232 + {{4{v_adj[3]}}, v_adj};
end
reg [2:0] hb_d = 3'b111, vb_d = 3'b111, hs_d = 0, vs_d = 0;
always @(posedge clk) if (ce_pix) begin
	hb_d <= {hb_d[1:0], h >= 288};
	vb_d <= {vb_d[1:0], v >= 224};
	hs_d <= {hs_d[1:0], h >= hs && h < hs + 12'd28};
	if (h == hs) vs_d[0] <= v >= vs && v < vs + 8'd4;
	vs_d[2:1] <= vs_d[1:0];
	hblank <= hb_d[2]; vblank <= vb_d[2]; hsync <= hs_d[2]; vsync <= vs_d[2];
	rgb <= (hb_d[2] | vb_d[2]) ? 24'd0 : {level(hi_q[0], lo_q[0]), level(hi_q[2], lo_q[2]), level(hi_q[1], lo_q[1])};
end

endmodule
