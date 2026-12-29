//============================================================================
//  Sky Army video: one 32 x 32 tile layer, each column scrolls by itself,
//  and 16 sprites of 16 x 16 pixels on top.
//
//  Everything is named the way the monitor scans. The player sees the picture
//  turned by 90 degrees.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,      // one of 8 clocks

	input       [8:0] h,
	input       [8:0] v,
	input             flip_x,
	input             flip_y,

	// processor
	input      [10:0] a,
	input       [7:0] din,
	input             vram_we,     // 8800-8fff, the picture uses the first half
	input             cram_we,     // 9000-93ff
	input             obj_we,      // 9800-985f, sprites and column scroll
	output      [7:0] vram_q,
	output      [7:0] cram_q,
	output      [7:0] obj_q,

	// ROM loading
	input      [10:0] rom_addr,
	input       [7:0] rom_data,
	input       [1:0] tile_wr,     // high, low bit of the pixel
	input       [1:0] spr_wr,
	input             pal_wr,

	output reg  [7:0] color        // palette PROM output: BBGGGRRR, one pixel after h
);

////////////////////   MEMORY   ////////////////////

wire [7:0] hf = h[7:0] ^ {8{flip_x}};
wire [7:0] vf = v[7:0] ^ {8{flip_y}};

wire [7:0] scroll, code, attr, obj;
wire [7:0] ty = vf + scroll;
wire [5:0] scan;                   // sprite engine

dpram #(7) obj_ram (.clk(clk), .a_addr(a[6:0]), .a_din(din), .a_we(obj_we), .a_dout(obj_q), .b_addr({1'b0, scan}), .b_dout(obj));

// second copy of the scroll values, so that tiles and sprites can be read together
rom #(5) scroll_ram (.clk(clk), .we(obj_we & (a[6:5] == 2'b10)), .waddr(a[4:0]), .din(din), .addr(hf[7:3]), .dout(scroll));

dpram #(11) vram (.clk(clk), .a_addr(a), .a_din(din), .a_we(vram_we), .a_dout(vram_q), .b_addr({1'b0, ty[7:3], hf[7:3]}), .b_dout(code));
dpram #(10) cram (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(cram_we), .a_dout(cram_q), .b_addr({ty[7:3], hf[7:3]}), .b_dout(attr));

////////////////////   TILES   ////////////////////

// The position is steady for 8 clocks: scroll, tile number, pixels, colour
wire [7:0] tile_hi, tile_lo;
rom #(11) tile_rom1 (.clk(clk), .we(tile_wr[1]), .waddr(rom_addr), .din(rom_data), .addr({code, ty[2:0]}), .dout(tile_hi));
rom #(11) tile_rom0 (.clk(clk), .we(tile_wr[0]), .waddr(rom_addr), .din(rom_data), .addr({code, ty[2:0]}), .dout(tile_lo));
wire [1:0] tile_px = {tile_hi[~hf[2:0]], tile_lo[~hf[2:0]]};

////////////////////   SPRITES   ////////////////////

// While a line is shown, the next one is put together in the other half of the
// line buffer. The half that was shown is cleared behind the beam. Of two
// sprites in one place the later one in memory is seen.
//
// 0: EF - first line   1: flip Y, flip X, picture   2: colour   3: first column
reg  [7:0] line;                   // the line that is being put together
reg        half = 0;               // the half that is shown
reg  [3:0] n;
reg  [2:0] st = 3'd7;              // 0-5 read and test, 6 draw, 7 done
reg  [7:0] so, sx;
reg  [2:0] sc;
reg  [3:0] row, col;

assign scan = {n, st[1:0]};

// A sprite in the flipped picture is the exact opposite of the normal one
// (9 bits: one that leaves at the end does not come back at the start)
wire [8:0] top  = flip_y ? (obj + 9'd1) : (9'h0EF - obj);
wire [8:0] dy   = line - top;
wire       fx   = so[6] ^ flip_x;
wire       fy   = so[7] ^ flip_y;
reg        hit;
reg  [3:0] dy_r;

wire [3:0] gx = col ^ {4{fx}};
wire [3:0] gy = dy_r ^ {4{fy}};
wire [7:0] spr_hi, spr_lo;
wire [10:0] spr_a = {so[5:0], gy[3], gx[3], gy[2:0]};
rom #(11) spr_rom1 (.clk(clk), .we(spr_wr[1]), .waddr(rom_addr), .din(rom_data), .addr(spr_a), .dout(spr_hi));
rom #(11) spr_rom0 (.clk(clk), .we(spr_wr[0]), .waddr(rom_addr), .din(rom_data), .addr(spr_a), .dout(spr_lo));

reg  [2:0] gx_d, sc_d;
reg  [8:0] px_d;
reg        draw_d = 0;
wire [1:0] spr_px = {spr_hi[~gx_d], spr_lo[~gx_d]};

wire start = ce_pix && (h == 9'd256);

always @(posedge clk) begin
	draw_d <= 0;
	case (st)
		3'd0: st <= 3'd1;
		3'd1: begin hit <= (dy[8:4] == 0); dy_r <= dy[3:0]; st <= 3'd2; end   // byte 0 is there
		3'd2: begin so <= obj; st <= 3'd3; end
		3'd3: begin sc <= {obj[0], obj[1], obj[2]}; st <= 3'd4; end
		3'd4: begin sx <= flip_x ? (8'd240 - obj) : obj; col <= 0; st <= 3'd6; end
		3'd6: begin
			gx_d <= gx[2:0];
			sc_d <= sc;
			px_d <= {1'b0, sx} + col;
			draw_d <= hit;
			col <= col + 1'd1;
			if (col == 4'd15 || !hit) begin n <= n + 1'd1; st <= (n == 4'd15) ? 3'd7 : 3'd0; end
		end
		default: ;
	endcase
	// v has just been shown and v + 1 is ready, so this is the one after that
	if (start) begin
		half <= ~half;
		line <= (v == 9'd262) ? 8'd0 : (v == 9'd263) ? 8'd1 : v[7:0] + 8'd2;
		n <= 0;
		st <= 0;
	end
end

// Sprites that leave the picture at the right edge do not come back at the left
wire       draw_we = draw_d && (spr_px != 0) && !px_d[8];

reg  [4:0] lb0[0:255];
reg  [4:0] lb1[0:255];
reg  [4:0] lb0_q, lb1_q;
wire       clear = ce_pix & ~h[8];
wire [7:0] a0 = half ? px_d[7:0] : h[7:0];
wire [7:0] a1 = half ? h[7:0] : px_d[7:0];
wire [4:0] d0 = half ? {sc_d, spr_px} : 5'd0;
wire [4:0] d1 = half ? 5'd0 : {sc_d, spr_px};
always @(posedge clk) begin
	if (half ? draw_we : clear) lb0[a0] <= d0;
	lb0_q <= lb0[a0];
end
always @(posedge clk) begin
	if (half ? clear : draw_we) lb1[a1] <= d1;
	lb1_q <= lb1[a1];
end
wire [4:0] line_px = half ? lb1_q : lb0_q;

////////////////////   COLOURS   ////////////////////

reg  [4:0] pen;
always @(posedge clk) pen <= (line_px[1:0] != 0) ? line_px : {attr[0], attr[1], attr[2], tile_px};

wire [7:0] pal_q;
rom #(5) palette (.clk(clk), .we(pal_wr), .waddr(rom_addr[4:0]), .din(rom_data), .addr(pen), .dout(pal_q));

always @(posedge clk) if (ce_pix) color <= pal_q;

endmodule
