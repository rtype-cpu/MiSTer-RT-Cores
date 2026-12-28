//============================================================================
//  M6100211A picture circuit: timing, 32 x 32 tiles, 64 sprites, palette
//
//  Pixel clock 6 MHz (12 MHz crystal), 383 pixels a line, 262 lines: 15.666 kHz,
//  59.79 Hz. No schematics are known. Notes on the same board (M6100211A, with
//  Prebillian) give 15.67 kHz and 60 Hz: with 6 MHz only 383 pixels fit the first,
//  260 to 263 lines the second. The board draws into picture memories (four HM50464); here every
//  line of sprites is prepared during the line before it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video #(parameter AS_MAME = 0)    // simulation: 100000 pixel clocks a picture, 256 lines, no sprites from the right edge to the left
(
	input             clk,
	input             ce_pix,
	input             flip,

	input             mem_wr,         // E000-FFFF
	input      [12:0] mem_a,
	input       [7:0] mem_d,
	input             pal_wr,
	input       [8:0] pal_wa,

	input             gfx_wr,
	input      [16:0] gfx_waddr,
	input       [7:0] rom_data,

	input       [3:0] h_adj,          // signed, moves the picture, 2 pixel steps
	input       [3:0] v_adj,          // signed, 1 line steps

	output reg  [8:0] h = 0,          // 0-382, the picture comes 4 pixels after 0-255
	output reg  [8:0] v = 9'd240,     // 0-261, the picture is 16-239
	output reg        vbl_start,      // line 240, one clock
	output            in_vbl,

	output reg [23:0] rgb,
	output reg        hblank = 1, vblank = 1, hsync = 0, vsync = 0
);

////////////////////   TIMING   ////////////////////

localparam [8:0] LINES = AS_MAME ? 9'd256 : 9'd262;
wire       longer = (v[2:0] == 3'd1) | (v[2:0] == 3'd3) | (v[2:0] == 3'd4) | (v[2:0] == 3'd6) | (v[2:0] == 3'd7);
wire [8:0] h_last = AS_MAME ? (longer ? 9'd390 : 9'd389) : 9'd382;
wire       line_end = (h == h_last);
always @(posedge clk) begin
	vbl_start <= 0;
	if (ce_pix) begin
		h <= line_end ? 9'd0 : h + 1'd1;
		if (line_end) begin
			v <= (v == LINES - 1'd1) ? 9'd0 : v + 1'd1;
			vbl_start <= (v == 9'd239);
		end
	end
end
assign in_vbl = (v < 9'd16) || (v > 9'd239);

// moving the sync later moves the picture earlier on the screen
// a new value is taken in the middle of the picture, so no sync pulse is ever cut or doubled
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && h == 9'd128 && v == 9'd128) begin ha <= h_adj; va <= v_adj; end
wire signed [10:0] hs_raw = $signed({2'b00, h}) - 11'sd308 + $signed({{6{ha[3]}}, ha, 1'b0});
wire        [10:0] hs_pos = hs_raw[10] ? hs_raw + 11'd383 : (hs_raw >= 11'sd383) ? hs_raw - 11'd383 : hs_raw;
wire signed [10:0] vs_raw = $signed({2'b00, v}) - 11'sd248 + $signed({{7{va[3]}}, va});
wire        [10:0] vs_pos = vs_raw[10] ? vs_raw + 11'd262 : (vs_raw >= 11'sd262) ? vs_raw - 11'd262 : vs_raw;
always @(posedge clk) if (ce_pix) begin
	hsync <= (hs_pos < 11'd32);
	if (hs_pos == 0) vsync <= (vs_pos < 11'd8);
end

////////////////////   TILES   ////////////////////

// four pixel pairs make a tile line; one slot of 8 pixels reads code, colour and four bytes
wire [7:0] xf = h[7:0] ^ {8{flip}};
wire [7:0] yf = v[7:0] ^ {8{flip}};
wire [7:0] code_q, attr_q;
wire       in_tiles = mem_wr & (mem_a[12:11] == 2'b01);
dpram #(10) tile_code(.clk(clk), .a_addr(mem_a[9:0]), .a_din(mem_d), .a_we(in_tiles & ~mem_a[10]), .a_dout(), .b_addr({yf[7:3], xf[7:3]}), .b_dout(code_q));
dpram #(10) tile_attr(.clk(clk), .a_addr(mem_a[9:0]), .a_din(mem_d), .a_we(in_tiles &  mem_a[10]), .a_dout(), .b_addr({yf[7:3], xf[7:3]}), .b_dout(attr_q));

// at h: tile data, h + 1: address, h + 2: byte
reg [16:0] ta;
reg        t_low, t_low2;
reg  [3:0] t_col, t_col2;
wire [7:0] tb_q, sb_q;
reg  [7:0] t_pix;
always @(posedge clk) if (ce_pix) begin
	ta     <= {1'b0, attr_q[2:0], code_q, yf[2:0], xf[2:1]};
	t_low  <= xf[0]; t_col <= attr_q[7:4];
	t_pix  <= {t_col, t_low ? tb_q[3:0] : tb_q[7:4]};
end

wire [16:0] sa;
dpram #(17) gfx(.clk(clk), .a_addr(gfx_wr ? gfx_waddr : ta), .a_din(rom_data), .a_we(gfx_wr), .a_dout(tb_q), .b_addr(sa), .b_dout(sb_q));

////////////////////   SPRITES   ////////////////////

wire        in_spr = mem_wr & (mem_a[12:8] == 5'd0);
reg   [6:0] n;
wire  [7:0] q0, q1, q2, q3;           // code and X8, X, Y, colour and bank
dpram #(6) spr0(.clk(clk), .a_addr(mem_a[7:2]), .a_din(mem_d), .a_we(in_spr & mem_a[1:0] == 0), .a_dout(), .b_addr(n[5:0]), .b_dout(q0));
dpram #(6) spr1(.clk(clk), .a_addr(mem_a[7:2]), .a_din(mem_d), .a_we(in_spr & mem_a[1:0] == 1), .a_dout(), .b_addr(n[5:0]), .b_dout(q1));
dpram #(6) spr2(.clk(clk), .a_addr(mem_a[7:2]), .a_din(mem_d), .a_we(in_spr & mem_a[1:0] == 2), .a_dout(), .b_addr(n[5:0]), .b_dout(q2));
dpram #(6) spr3(.clk(clk), .a_addr(mem_a[7:2]), .a_din(mem_d), .a_we(in_spr & mem_a[1:0] == 3), .a_dout(), .b_addr(n[5:0]), .b_dout(q3));

reg   [8:0] line;                     // the line that is prepared, the one after the line on the screen
wire  [8:0] line_n = (v == LINES - 1'd1) ? 9'd0 : v + 1'd1;
wire  [7:0] lf  = line[7:0] ^ {8{flip}};
wire  [8:0] row = {1'b0, lf} - {1'b0, q2};
wire        hit = (row[8:4] == 0);
reg   [1:0] st = 0;
reg   [3:0] p, rs, cs;
reg   [9:0] code;
reg   [8:0] sx;
reg         p_we, p_low;
reg   [8:0] p_x;
reg   [3:0] p_col;
assign sa = {code, rs[3], p[3], rs[2:0], p[2:1]};
wire  [3:0] s_pen = p_low ? sb_q[3:0] : sb_q[7:4];

always @(posedge clk) begin
	p_we <= 0;
	case (st)
		1: st <= 2;                       // the sprite is read
		2: begin
			code <= {q3[3:0], q0[7:2]}; sx <= {q0[0], q1}; rs <= row[3:0]; cs <= q3[7:4]; p <= 0;
			if (hit) st <= 3;
			else if (n == 7'd63) st <= 0;
			else begin n <= n + 1'd1; st <= 1; end
		end
		3: begin
			p_we <= 1; p_x <= sx + p; p_low <= p[0]; p_col <= cs;
			p <= p + 1'd1;
			if (p == 4'd15) begin
				if (n == 7'd63) st <= 0; else begin n <= n + 1'd1; st <= 1; end
			end
		end
		default: ;
	endcase
	if (ce_pix && h == 9'd382) begin st <= 1; n <= 0; p_we <= 0; line <= (line_n == LINES - 1'd1) ? 9'd0 : line_n + 1'd1; end
end
// The place of a sprite has 9 bits. A sprite from 1F1 on comes in at the left edge, not in MAME.
wire [8:0] p_xf = flip ? 9'd255 - p_x : p_x;
wire       p_vis = ~p_xf[8] & ~(AS_MAME & sx8);
reg        sx8;
always @(posedge clk) sx8 <= sx[8];

// two lines: one is shown and cleared, one is filled
reg  [8:0] x3;                        // the pixel that the line buffer gives with t_pix
wire [7:0] lb0, lb1;
reg        shown;                     // bank that is shown
wire       wr_s = p_we & p_vis & (s_pen != 0);
wire       clr  = ce_pix & ~x3[8];
dpram #(8) buf0(.clk(clk), .a_addr(shown ? p_xf[7:0] : x3[7:0]), .a_din(shown ? {p_col, s_pen} : 8'd0), .a_we(shown ? wr_s : clr), .a_dout(), .b_addr(x3[7:0]), .b_dout(lb0));
dpram #(8) buf1(.clk(clk), .a_addr(shown ? x3[7:0] : p_xf[7:0]), .a_din(shown ? 8'd0 : {p_col, s_pen}), .a_we(shown ? clr : wr_s), .a_dout(), .b_addr(x3[7:0]), .b_dout(lb1));

////////////////////   OUTPUT   ////////////////////

// h: address of the tile, h + 1: ta, h + 2: t_pix, h + 3: colour number, h + 4: colour
wire       act0 = (h < 9'd256);
always @(posedge clk) if (ce_pix) begin
	x3 <= (h == 9'd1) ? 9'd0 : x3[8] ? 9'd256 : x3 + 1'd1;
	if (h == 9'd382) begin shown <= line_n[0]; end
end

reg  [8:0] pa;
wire [7:0] pq;
wire [7:0] lb = shown ? lb1 : lb0;
dpram #(9) palette(.clk(clk), .a_addr(pal_wa), .a_din(mem_d), .a_we(pal_wr), .a_dout(), .b_addr(pa), .b_dout(pq));
reg [2:0] hb;
reg [2:0] vb;
always @(posedge clk) if (ce_pix) begin
	pa  <= (lb[3:0] != 0) ? {1'b0, lb} : {1'b1, t_pix};
	hb  <= {hb[1:0], ~act0};
	vb  <= {vb[1:0], in_vbl};
	rgb <= {pq[3:0], pq[3:0], pq[5:4], pq[1:0], pq[5:4], pq[1:0], pq[7:6], pq[1:0], pq[7:6], pq[1:0]};
	hblank <= hb[2]; vblank <= vb[2];
end

endmodule
