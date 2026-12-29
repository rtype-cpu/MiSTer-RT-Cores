//============================================================================
//  Space Cyclone picture: stars, a bitmap of three planes, one large sprite
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input             flip,

	input       [7:0] h,
	input       [8:0] v,
	input       [5:0] frame,        // makes the stars blink

	input       [7:0] spr_x, spr_y,
	input       [1:0] spr_colour,
	input       [2:0] spr_code,
	input       [7:0] scroll,

	output     [12:0] vram_a,       // 32 bytes for each line
	input      [23:0] vram_q,       // blue, green, red

	// 0000 sprites (2 KB)  0800 sprite colours (1 KB)  0C00 stars (1 KB)
	input             rom_wr,
	input      [11:0] rom_addr,
	input       [7:0] rom_data,

	output reg  [2:0] rgb,          // red, green, blue, for the dot before h
	output            touch         // the sprite is on a white dot of the bitmap
);

wire [7:0] x = h ^ {8{flip}};
wire [7:0] y = flip ? 8'd223 - v[7:0] : v[7:0];

// ---------------------------------------------------------------- bitmap
assign vram_a = {y, x[7:3]};
wire [7:0] plane_b = vram_q[23:16], plane_g = vram_q[15:8], plane_r = vram_q[7:0];
wire [2:0] map = {plane_b[x[2:0]], plane_g[x[2:0]], plane_r[x[2:0]]};

// ---------------------------------------------------------------- sprite
// 32 x 32 dots. A higher position is further left and further up.
wire signed [9:0] sx = $signed({2'b00, x}) - 10'sd224 + $signed({2'b00, spr_x});
wire signed [9:0] sy = $signed({2'b00, y}) - 10'sd224 + $signed({2'b00, spr_y});
wire        spr_on = (sx[9:5] == 0) && (sy[9:5] == 0);
wire  [7:0] spr_q, pal_q, star_q;
wire  [3:0] spr_hi = spr_q[7:4], spr_lo = spr_q[3:0];
wire  [1:0] spr_dot = spr_on ? {spr_hi[~sx[1:0]], spr_lo[~sx[1:0]]} : 2'd0;

dpram #(11) spr_rom
(
	.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[11]), .a_dout(),
	.b_addr({spr_code, sx[4:2], sy[4:0]}), .b_dout(spr_q)
);
dpram #(10) spr_pal
(
	.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[11:10] == 2'd2)), .a_dout(),
	.b_addr({6'd0, spr_colour, spr_dot}), .b_dout(pal_q)
);

// ---------------------------------------------------------------- stars
// One dot of an 8 x 8 cell. The brightness number in the PROM decides when it blinks.
wire [7:0] star_x = x + scroll;
wire [7:0] star_y = y + 8'd32;
wire [5:0] star_t = frame + {star_q[3:0], 2'b00};
wire       star_on = (&star_x[2:0]) & (&star_y[2:0]) & (x[7:6] != 0) & (star_q[3:0] != 0);

dpram #(10) star_rom
(
	.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[11:10] == 2'd3)), .a_dout(),
	.b_addr({star_y[7:3], star_x[7:3]}), .b_dout(star_q)
);

// ---------------------------------------------------------------- order
assign touch = (spr_dot != 0) & (&map);
always @(posedge clk) if (ce_pix) begin
	if      (spr_dot != 0) rgb <= pal_q[2:0];
	else if (map != 0)     rgb <= {map[0], map[1], map[2]};
	else if (star_on)      rgb <= {star_t[3], star_t[4], star_t[5]};
	else                   rgb <= 0;
end

endmodule
