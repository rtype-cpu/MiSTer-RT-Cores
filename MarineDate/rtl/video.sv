//============================================================================
//  Marine Date picture and collision detection
//
//  From the back: the sea (a colour gradient from a PROM), 32 x 32 characters
//  of 8 x 8 pixels, object 1 (the octopus), object 2 (mermaid, shark, ...).
//  Each object is one picture of 32 x 32 pixels.
//
//  Everything is looked up anew for each pixel, there are 8 clocks for that.
//
//  2026-12-30: option round (Octopus Touch in the menu) added, the rest is unchanged
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,         // 39.948 MHz
	input             reset,
	input             hold,        // pause: the collision chip keeps what it has seen
	input             ce_pix,      // one clock in 8
	input             mame,        // simulation only: sea exactly as in MAME
	input             round,       // collision shape: 0 as in MAME, 1 the disc in PROM mg16 (a guess)

	input       [8:0] h,
	input       [8:0] v,
	input             hblank_in, vblank_in, hsync_in, vsync_in,

	input             flip,        // the board's own flip, for the cocktail table
	input             turn,        // added by this core: turns the finished picture

	// registers
	input       [4:0] layer,       // 4 red sea, 3 sea, 2 not known, 1 object 2, 0 object 1
	input       [7:0] obj1_pic, obj1_x, obj1_y,
	input       [7:0] obj2_pic, obj2_x, obj2_y,

	// character RAM, processor side
	input       [9:0] vram_addr,
	input       [7:0] vram_din,
	input             vram_we,
	output      [7:0] vram_dout,

	// PC3259
	input       [1:0] col_reg,
	output reg  [7:0] col_dout,

	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync
);

//////////////////////////////   position   //////////////////////////////

wire [7:0] sx = turn ? ~h[7:0] : h[7:0];
wire [7:0] sy = turn ? 8'd31 - v[7:0] : v[7:0];     // 287 - v
// place in the character map
wire [7:0] tx = flip ? sx : ~sx;
wire [7:0] ty = flip ? sy : 8'd31 - sy;

//////////////////////////////   characters   //////////////////////////////

wire [7:0] code;
dpram #(10, 8) vram (.clk(clk), .a_addr(vram_addr), .a_din(vram_din), .a_we(vram_we), .a_dout(vram_dout),
	.b_addr({ty[7:3], tx[7:3]}), .b_dout(code));

wire [7:0] g2, g1, g0;
wire tile_wr = rom_wr && rom_addr[15:13] == 3'b010;            // 4000-57ff
rom #(11, 8) mg11 (.clk(clk), .we(tile_wr && rom_addr[12:11] == 0), .waddr(rom_addr[10:0]), .din(rom_data), .addr({code, ty[2:0]}), .dout(g2));
rom #(11, 8) mg10 (.clk(clk), .we(tile_wr && rom_addr[12:11] == 1), .waddr(rom_addr[10:0]), .din(rom_data), .addr({code, ty[2:0]}), .dout(g1));
rom #(11, 8) mg09 (.clk(clk), .we(tile_wr && rom_addr[12:11] == 2), .waddr(rom_addr[10:0]), .din(rom_data), .addr({code, ty[2:0]}), .dout(g0));
wire [2:0] tile = {g2[tx[2:0]], g1[tx[2:0]], g0[tx[2:0]]};

//////////////////////////////   objects   //////////////////////////////

wire [1:0] o1, o2;
wire [10:0] rel1;      // {inside, line, pixel} in object 1
wire       head;       // this pixel is in the middle of object 1
object mg12
(
	.clk(clk), .sx(sx), .sy(sy), .pic(obj1_pic), .x(obj1_x), .y(obj1_y), .middle(head), .rel(rel1), .pix(o1),
	.we(rom_wr && rom_addr[15:12] == 4'h6), .waddr(rom_addr[11:0]), .din(rom_data)
);
object mg13
(
	.clk(clk), .sx(sx), .sy(sy), .pic(obj2_pic), .x(obj2_x), .y(obj2_y), .middle(), .rel(), .pix(o2),
	.we(rom_wr && rom_addr[15:12] == 4'h7), .waddr(rom_addr[11:0]), .din(rom_data)
);

//////////////////////////////   colours   //////////////////////////////

wire [7:0] c_tile, c_obj, c_sea;
wire prom_wr = rom_wr && rom_addr[15:12] == 4'h8;              // mg14, mg15, mg16, mg17
wire obj2_on = layer[1] && o2 != 0;
wire obj1_on = layer[0] && o1 != 0;
// PROM mg17 has 24 shades, 8 pixels each: just the 192 pixels between the score
// lines. The other 8 places are black, for the 32 pixels above and below.
// MAME gives the upper 32 pixels the brightest shade instead.
wire [7:0] sea_x = (flip ? ~sx : sx) - 8'd32;                  // 0 at the surface
wire [4:0] sea_a = (mame && sea_x[7:5] == 3'b111) ? 5'd0 : sea_x[7:3];
wire       water = sea_a < 5'd24;
rom #(5, 8) mg14 (.clk(clk), .we(prom_wr && rom_addr[6:5] == 0), .waddr(rom_addr[4:0]), .din(rom_data), .addr({2'b00, tile}), .dout(c_tile));
rom #(5, 8) mg15 (.clk(clk), .we(prom_wr && rom_addr[6:5] == 1), .waddr(rom_addr[4:0]), .din(rom_data),
	.addr(obj2_on ? {1'b0, obj2_pic[1:0], o2} : {1'b1, obj1_pic[1:0], o1}), .dout(c_obj));
rom #(5, 8) mg17 (.clk(clk), .we(prom_wr && rom_addr[6:5] == 3), .waddr(rom_addr[4:0]), .din(rom_data), .addr(sea_a), .dout(c_sea));

// The PROM bits are inverted. Two bits per colour, the third halves red or blue.
wire [7:0] c = ~((obj1_on | obj2_on) ? c_obj : c_tile);
wire [7:0] r = {4{c[1:0]}}, g = {4{c[4:3]}}, b = {4{c[6:5]}};
wire       sea = ~obj1_on & ~obj2_on & (tile == 0);

always @(posedge clk) if (ce_pix) begin
	{hblank, vblank, hsync, vsync} <= {hblank_in, vblank_in, hsync_in, vsync_in};
	if (hblank_in | vblank_in) rgb <= 0;
	else if (sea) rgb <= (layer[3] & water) ? {{8{layer[4]}}, 8'd0, ~c_sea} : 24'd0;
	else rgb <= {c[2] ? r : r >> 1, g, c[7] ? b : b >> 1};
end

//////////////////////////////   collisions   //////////////////////////////
// The chip watches the picture. It keeps the place of the first touch between
// object 1 and a character, and between the two objects. The program reads the
// result of the last picture at the start of the vertical blanking.
// With the picture turned the first place comes last.

// Option round, a guess and not known from the board: PROM mg16, unused in MAME, holds a disc of
// 8 x 8 pixels with the place and the size of the octopus's head. With the option on this disc touches
// the characters, in place of the object's own pixels. Its address is {line in the object, 1}, its bit
// the pixel - 12. The program never sets bit 2 of port 0D, which could be the switch for this PROM.
// The option is taken over between two pictures.
wire [7:0] m16;
rom #(5, 8) mg16 (.clk(clk), .we(prom_wr && rom_addr[6:5] == 2), .waddr(rom_addr[4:0]), .din(rom_data), .addr({rel1[8:5], 1'b1}), .dout(m16));
wire [4:0] mx     = rel1[4:0] - 5'd12;
wire       disc   = rel1[10] & (mx < 8) & (rel1[9:5] >= 12) & (rel1[9:5] < 20) & m16[mx[2:0]];
reg        shape = 0;

reg        t_hit, o_hit, t_res, o_res;
reg  [9:0] t_pos, o_pos, t_out, o_out;
wire       vis    = ~hblank_in & ~vblank_in;
wire       t_now  = vis & layer[0] & (shape ? disc : head & (o1 != 0)) & (tile != 0);
wire       o_now  = vis & layer[0] & layer[1] & (o1 != 0) & (o2 != 0);
wire [4:0] colm   = sx[7:3] - 5'd1;
wire [4:0] rowm   = sy[7:3] - 5'd4;
wire [9:0] o_adr  = {sy[7:3], colm};
wire [9:0] t_adr  = flip ? o_adr : ~{rowm, colm};

always @(posedge clk) if (reset) {t_hit, o_hit, t_res, o_res, t_pos, o_pos, t_out, o_out} <= 0;
else if (ce_pix & ~hold) begin
	if (h == 0 && v == 9'd256) begin
		{t_res, o_res, t_out, o_out} <= {t_hit, o_hit, t_pos, o_pos};
		{t_hit, o_hit, t_pos, o_pos} <= 0;
		shape <= round;
	end
	else begin
		if (t_now) begin t_hit <= 1; if (~t_hit | turn) t_pos <= t_adr; end
		if (o_now) begin o_hit <= 1; if (~o_hit | turn) o_pos <= o_adr; end
	end
end

always @* case (col_reg)
	0: col_dout = {o_out[3:0], t_out[3:0]};
	1: col_dout = {o_out[7:4], t_out[7:4]};
	2: col_dout = {2'b00, o_out[9:8], 2'b00, t_out[9:8]};
	3: col_dout = {o_res, 3'b000, t_res, 3'b000};
endcase

endmodule

//============================================================================
//  One object: 16 pictures of 32 x 32 pixels, 2 bits per pixel
//============================================================================
module object
(
	input             clk,
	input       [7:0] sx, sy,
	input       [7:0] pic,          // 7 flip y (active low), 6 flip x, 5:3 and 2 picture, 1:0 colour
	input       [7:0] x, y,
	output            middle,
	output     [10:0] rel,
	output      [1:0] pix,

	input             we,
	input      [11:0] waddr,
	input       [7:0] din
);

// 4 pixels and 1 line late, as in MAME: the program moves its limits for the
// octopus by 5 pixels when the picture is flipped (084A), which fits.
// The object does not go around the edge of the picture.
wire [7:0] x0 = x + 8'd4, y0 = y + 8'd1;
wire [7:0] dx = sx - x0, dy = sy - y0;
wire       in = (sx >= x0) && (sy >= y0) && (dx[7:5] == 0) && (dy[7:5] == 0);
assign rel = {in, dy[4:0], dx[4:0]};
assign middle = in && dx[4:0] >= 12 && dx[4:0] <= 20 && dy[4:0] >= 12 && dy[4:0] <= 20;

wire [4:0] px = dx[4:0] ^ {5{pic[6]}};
wire [4:0] py = dy[4:0] ^ {5{~pic[7]}};
wire [7:0] d;
rom #(12, 8) mem (.clk(clk), .we(we), .waddr(waddr), .din(din), .addr({pic[2], pic[5:3], ~px[4:2], py}), .dout(d));
assign pix = in ? {d[{1'b1, ~px[1:0]}], d[{1'b0, ~px[1:0]}]} : 2'd0;

endmodule
