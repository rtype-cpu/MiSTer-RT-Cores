//============================================================================
//  Jaleco NB-8202 video board (Naughty Boy), as used by Progressive Music Trivia
//
//  384 dots by 256 lines at 6 MHz: 15.625 kHz, 61.04 Hz; 288 x 224 are visible.
//  Two layers of 8 x 8 characters. The 32 columns in the middle scroll in a
//  map of 64 x 28; two columns on each side stand still and come from 700-76F.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module music_video
(
	input             clk,
	input             ce_pix,
	input             as_mame,     // simulation: 96 dots longer
	input             hold,

	input             char_wr, prom_wr,
	input      [13:0] rom_addr,    // lower layer 0000 1000, upper layer 2000 3000; colours 000 low, 100 high
	input       [7:0] rom_data,

	input      [10:0] cpu_a,
	input       [7:0] cpu_do,
	input             fg_wr, bg_wr,
	output      [7:0] fg_q, bg_q,

	input             flip,
	input       [1:0] pal,         // bit 1 is also the upper half of the characters
	input       [7:0] scroll,
	output            vb_start,

	output reg [23:0] rgb,
	output reg        hblank = 1, vblank = 1, hsync = 0, vsync = 0,
	input       [3:0] h_adj, v_adj
);

reg  [8:0] h = 0;
reg  [7:0] v = 0;
wire       last = h == (as_mame && v == 255 ? 9'd479 : 9'd383);
always @(posedge clk) if (ce_pix) begin
	h <= last ? 9'd0 : h + 1'd1;
	if (last) v <= v + 1'd1;
end

// The T80 looks at its interrupt inputs earlier than a Z80
assign vb_start = v == 223 && h == 376;

////////////////////   place in the maps   ////////////////////

wire [8:0] x  = flip ? 9'd287 - h : h;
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
dpram #(8, 4) ic64(.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr & ~rom_addr[8]), .a_dout(), .b_addr(col), .b_dout(lo_q));
dpram #(8, 4) ic63(.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr &  rom_addr[8]), .a_dout(), .b_addr(col), .b_dout(hi_q));

function [7:0] level(input hi, lo);                    // 130 and 270 ohm
	case ({hi, lo}) 2'd0: level = 8'd0; 2'd1: level = 8'd83; 2'd2: level = 8'd172; 2'd3: level = 8'd255; endcase
endfunction

////////////////////   blanking and sync, as late as the dots   ////////////////////

reg  [8:0] hs = 9'd308;                              // 300 to 315, a new value waits for the next picture
reg  [7:0] vs = 8'd236;                              // 228 to 243
always @(posedge clk) if (ce_pix && v == 0 && h == 0) begin
	hs <= 9'd308 + {{5{h_adj[3]}}, h_adj};
	vs <= 8'd236 + {{4{v_adj[3]}}, v_adj};
end
reg [2:0] hb_d = 3'b111, vb_d = 3'b111, hs_d = 0, vs_d = 0;
always @(posedge clk) if (ce_pix) begin
	hb_d <= {hb_d[1:0], h >= 288};
	vb_d <= {vb_d[1:0], v >= 224};
	hs_d <= {hs_d[1:0], h >= hs && h < hs + 9'd28};
	if (h == hs) vs_d[0] <= v >= vs && v < vs + 8'd3;
	vs_d[2:1] <= vs_d[1:0];
	hblank <= hb_d[2]; vblank <= vb_d[2]; hsync <= hs_d[2]; vsync <= vs_d[2];
	rgb <= (hb_d[2] | vb_d[2]) ? 24'd0 : {level(hi_q[0], lo_q[0]), level(hi_q[2], lo_q[2]), level(hi_q[1], lo_q[1])};
end

endmodule
