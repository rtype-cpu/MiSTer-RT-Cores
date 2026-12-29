//============================================================================
//  Submarine video: one 32 x 32 tile layer, each column scrolls by itself,
//  and 32 sprites of 16 x 32 pixels.
//
//  Everything is named the way the monitor scans. The player sees the picture
//  turned by 90 degrees.
//
//  The program shows how the sprites are placed:
//  - It turns the sprites itself when the screen is flipped (04b3-04e0). With
//    its numbers the flipped picture is the exact opposite of the normal one
//    only if the first line of a sprite is E1 - Y, and if X is one more in the
//    flipped position.
//  - It writes Y - 1 to the last five sprites (03fe-0403), because the board
//    needs one less there: E0 - Y. The title picture, made of 24 sprites, only
//    fits together that way.
//  MAME uses E0 - Y for all of them.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,      // one of 8 clocks
	input             mame,        // simulation only: sprite positions as in MAME

	input       [8:0] h,
	input       [8:0] v,
	input             flip,

	// processor
	input      [12:0] a,
	input       [7:0] din,
	input             attr_we,     // c000-c3ff
	input             vram_we,     // c400-c7ff
	input             spr0_we,     // d000-d03f
	input             spr1_we,     // d800-d85f, sprites and column scroll
	output      [7:0] attr_q,
	output      [7:0] vram_q,
	output      [7:0] spr0_q,
	output      [7:0] spr1_q,

	// ROM loading
	input      [13:0] rom_addr,
	input       [7:0] rom_data,
	input       [2:0] tile_wr,
	input       [2:0] obj_wr,
	input       [2:0] rgb_wr,      // red, green, blue
	input       [1:0] lut_wr,      // high, low half of the colour number

	output reg [11:0] rgb          // one pixel after h
);

////////////////////   TILES   ////////////////////

// The address is steady for 8 clocks. Each memory needs one of them.
wire [7:0] hf = h[7:0] ^ {8{flip}};
wire [7:0] vf = v[7:0] ^ {8{flip}};

wire [7:0] scroll, code, attr;
wire [7:0] ty = vf + scroll;

wire [5:0] scan0;                  // sprite engine
wire [7:0] obj0, obj1;

dpram #(6) spr0_ram (.clk(clk), .a_addr(a[5:0]), .a_din(din), .a_we(spr0_we), .a_dout(spr0_q), .b_addr(scan0), .b_dout(obj0));
dpram #(7) spr1_ram (.clk(clk), .a_addr(a[6:0]), .a_din(din), .a_we(spr1_we), .a_dout(spr1_q), .b_addr({1'b0, scan0}), .b_dout(obj1));

// second copy of the scroll values, so that tiles and sprites can be read together
wire [7:0] scroll_unused;
dpram #(5) scroll_ram (.clk(clk), .a_addr(a[4:0]), .a_din(din), .a_we(spr1_we & (a[6:5] == 2'b10)), .a_dout(scroll_unused),
	.b_addr(hf[7:3]), .b_dout(scroll));

dpram #(10) vram (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(vram_we), .a_dout(vram_q), .b_addr({ty[7:3], hf[7:3]}), .b_dout(code));
dpram #(10) aram (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(attr_we), .a_dout(attr_q), .b_addr({ty[7:3], hf[7:3]}), .b_dout(attr));

wire [13:0] tile_a = {attr[7:5], code, ~ty[2:0]};
wire [7:0] tile_d[3];
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : tiles
	rom #(14) tile_rom (.clk(clk), .we(tile_wr[i]), .waddr(rom_addr), .din(rom_data), .addr(tile_a), .dout(tile_d[i]));
end endgenerate

wire [2:0] tile_px = {tile_d[2][~hf[2:0]], tile_d[1][~hf[2:0]], tile_d[0][~hf[2:0]]};

////////////////////   SPRITES   ////////////////////

// While a line is shown, the next one is put together in the other half of the
// line buffer. The half that was shown is cleared behind the beam.
reg  [8:0] line;                   // the line that is being put together
reg        half = 0;               // the half that is shown
reg  [4:0] n;
reg  [4:0] st = 5'd31;             // 0-3 read and test, 4-20 draw, 31 done
reg  [7:0] sx, sc, sa, sy;
reg        fx;

assign scan0 = {n, st[0]};         // st 0: X and attribute, st 1: tile and Y

wire       late  = (n >= 5'd27) & ~mame;
wire [7:0] top   = (mame ? 8'hE0 : 8'hE1) - sy - {7'd0, late};
wire [8:0] dy    = line - {1'b0, top};
// 8 bit counters: a sprite that leaves at the end comes back at the start
wire       hit   = mame ? (dy < 9'd32) : (dy[7:5] == 0);
wire [4:0] row   = dy[4:0] ^ {5{~sa[6]}};

// X counts the other way in the flipped position (attribute bit 7)
wire [7:0] left  = (sa[7] ^ flip) ? sx : (8'hE0 - sx);

reg  [4:0] col;
wire [3:0] gx    = col[3:0] ^ {4{fx}};
wire [4:0] grow  = ~row;
wire [13:0] obj_a = {sc, grow[4:3], ~gx[3], grow[2:0]};
wire [7:0] obj_d[3];
generate for (i = 0; i < 3; i = i + 1) begin : objs
	rom #(14) obj_rom (.clk(clk), .we(obj_wr[i]), .waddr(rom_addr), .din(rom_data), .addr(obj_a), .dout(obj_d[i]));
end endgenerate

reg  [2:0] gx_d;
reg  [8:0] px_d;
reg        draw_d;
wire [2:0] obj_px = {obj_d[2][~gx_d], obj_d[1][~gx_d], obj_d[0][~gx_d]};

wire       start = ce_pix && (h == 9'd256);

always @(posedge clk) begin
	draw_d <= 0;
	if (start) begin
		half <= ~half;
		n <= 0;
		st <= 0;
	end
	else case (st)
		5'd0: st <= 5'd1;                                    // address of X and attribute
		5'd1: begin sx <= obj0; sa <= obj1; st <= 5'd2; end   // they arrive
		5'd2: begin sc <= obj0; sy <= obj1; st <= 5'd3; end   // tile and Y arrive
		5'd3: begin
			col <= 0;
			fx <= flip;
			if (hit) st <= 5'd4;
			else begin n <= n + 1'd1; st <= (n == 5'd31) ? 5'd31 : 5'd0; end
		end
		5'd4: begin
			gx_d <= gx[2:0];
			px_d <= {1'b0, left} + col + {8'd0, flip & ~mame};
			draw_d <= 1;
			col <= col + 1'd1;
			if (col == 5'd15) begin n <= n + 1'd1; st <= (n == 5'd31) ? 5'd31 : 5'd0; end
		end
		default: ;
	endcase
end

// v has just been shown and v + 1 is ready, so this is the one after that
wire [8:0] total = mame ? 9'd256 : 9'd264;
wire [8:0] v2    = v + 9'd2;
always @(posedge clk) if (start) line <= (v2 >= total) ? v2 - total : v2;

// The attribute of the sprite is used one clock after the last pixel address
reg [5:0] color_d;
always @(posedge clk) color_d <= sa[5:0];

wire       draw_we = draw_d && (obj_px != 0) && !(mame && px_d[8]);

reg  [8:0] lb0[0:255];
reg  [8:0] lb1[0:255];
reg  [8:0] lb0_q, lb1_q;
wire       clear = ce_pix & ~h[8];
wire [7:0] a0 = half ? px_d[7:0] : h[7:0];
wire [7:0] a1 = half ? h[7:0] : px_d[7:0];
wire [8:0] d0 = half ? {color_d, obj_px} : 9'd0;
wire [8:0] d1 = half ? 9'd0 : {color_d, obj_px};
always @(posedge clk) begin
	if (half ? draw_we : clear) lb0[a0] <= d0;
	lb0_q <= lb0[a0];
end
always @(posedge clk) begin
	if (half ? clear : draw_we) lb1[a1] <= d1;
	lb1_q <= lb1[a1];
end
wire [8:0] spr_px = half ? lb1_q : lb0_q;

////////////////////   COLOURS   ////////////////////

// The score is in the last four columns, the sprites stay behind it.
wire       score = (hf[7:5] == 3'd7) || (mame && (hf == 8'd223));

// scroll, tile number, tile data: ready 3 clocks after h changes
reg  [9:0] pen;
always @(posedge clk)
	pen <= (score || spr_px[2:0] == 0) ? {2'b10, attr[4:0], tile_px} : {1'b0, spr_px};

wire [3:0] hi, lo, r, g, b;
rom #(10, 4) lut_hi (.clk(clk), .we(lut_wr[1]), .waddr(rom_addr[9:0]), .din(rom_data[3:0]), .addr(pen), .dout(hi));
rom #(10, 4) lut_lo (.clk(clk), .we(lut_wr[0]), .waddr(rom_addr[9:0]), .din(rom_data[3:0]), .addr(pen), .dout(lo));
rom #(8, 4) red   (.clk(clk), .we(rgb_wr[2]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr({hi, lo}), .dout(r));
rom #(8, 4) green (.clk(clk), .we(rgb_wr[1]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr({hi, lo}), .dout(g));
rom #(8, 4) blue  (.clk(clk), .we(rgb_wr[0]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr({hi, lo}), .dout(b));

always @(posedge clk) if (ce_pix) rgb <= {r, g, b};

endmodule
