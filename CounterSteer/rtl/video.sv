//============================================================================
//  Counter Steer picture
//
//  Map:     64 x 64 tiles of 16 x 16, turned by any angle, always behind.
//  Sprites: 32 of 16 pixels wide and 16 to 64 high. The later one in the
//           memory is in front.
//  Text:    32 x 32 characters of 8 x 8, always in front.
//  256 colours from three PROMs, three bits for each of red, green and blue.
//
//  The map moves by a whole pixel on one axis and by slope/256 pixels on the
//  other one, from pixel to pixel and from line to line. "turn" picks the
//  octant. The tile ROMs hold every tile twice, the second time with rows and
//  columns exchanged, for the octants where the picture runs along the tile's
//  columns. Here one copy is enough.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [7:0] x,             // both change with ce_pix
	input       [8:0] y,
	input             hblank,
	input             line_end,
	input             flip,

	input       [9:0] scroll_x,
	input       [9:0] scroll_y,
	input       [2:0] bg_color,
	input       [2:0] turn,
	input       [7:0] slope,

	// main processor
	input       [9:0] ma,
	input       [7:0] md,
	input             spr_we,
	input             fg_we,
	input             attr_we,
	output      [7:0] spr_q,
	output      [7:0] fg_q,
	output      [7:0] attr_q,

	// second processor
	input      [11:0] map_a,
	input       [7:0] sd,
	input             map_we,
	output      [7:0] map_q,

	// 16000 text (2000)  18000 sprites (18000)  30000 map (10000)  40000 its third plane (8000)  48000 colours (300)
	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	output reg  [8:0] rgb            // three ce_pix after x and y. Red, green, blue
);

////////////////////   MAP   ////////////////////

reg [7:0] px, px2, py;
reg       shows = 0, shows2 = 0;     // px, px2 are in the picture
always @(posedge clk) if (ce_pix) begin
	shows <= ~hblank; shows2 <= shows;
	px    <= x ^ {8{flip}}; px2 <= px;
	py    <= y[7:0] ^ {8{flip}};
end

// Steps for one pixel to the right (a: along the map's x, b: along its y), in 1/256.
// One line down is (-b, a). The fixed point is at 256, 256 of the screen.
wire signed [9:0] one = 10'sd256;
wire signed [9:0] frc = turn[0] ? $signed({2'b00, slope}) : -$signed({2'b00, slope});
wire signed [9:0] a0  = turn[1] ? frc : one;
wire signed [9:0] b0  = turn[1] ? -one : frc;
reg  signed [9:0] a, b;
wire signed [9:0] dx = $signed({2'b11, px});
wire signed [9:0] dy = $signed({2'b11, py});
reg signed [19:0] xa, xb, ya, yb;
reg [17:0] mu, mv;                   // place in the map, 10.8
always @(posedge clk) begin
	a  <= turn[2] ? -a0 : a0;
	b  <= turn[2] ? -b0 : b0;
	xa <= dx * a; xb <= dx * b; ya <= dy * a; yb <= dy * b;
	if (ce_pix) begin
		mu <= {turn[1] ? scroll_y : scroll_x, 8'd0} + xa[17:0] - yb[17:0];
		mv <= {turn[1] ? scroll_x : scroll_y, 8'd0} + xb[17:0] + ya[17:0];
	end
end
wire [9:0] u = mu[17:8], w = mv[17:8];

wire [7:0] map_t;
ram2 #(12) map_ram (.clk(clk), .a_addr(map_a), .a_din(sd), .a_we(map_we), .a_dout(map_q), .b_addr({w[9:4], u[9:4]}), .b_din(8'd0), .b_we(1'b0), .b_dout(map_t));

// Four ROMs hold the lines 0-3, 4-7 ... of the tiles, one line each. Tiles 100-1FF and
// 300-3FF are the turned copies and are left out.
wire [18:0] bg_w  = rom_addr - 19'h30000;
wire [18:0] bg_w3 = rom_addr - 19'h40000;
wire  [7:0] bg_d, bg_e;
wire [14:0] bg_a  = {w[1:0], bg_color[0], map_t, w[3:2], u[3:2]};
rom #(15) bg_rom  (.clk(clk), .we(rom_wr && bg_w  < 19'h10000 && ~bg_w[12]),  .waddr({bg_w[15:13], bg_w[11:0]}),   .din(rom_data), .addr(bg_a), .dout(bg_d));
rom #(14) bg_rom3 (.clk(clk), .we(rom_wr && bg_w3 < 19'h08000 && ~bg_w3[12]), .waddr({bg_w3[14:13], bg_w3[11:0]}), .din(rom_data), .addr({bg_a[14:13], bg_a[11:0]}), .dout(bg_e));
wire [2:0] bg_p = {bg_e[{bg_color[0], u[1:0]}], bg_d[{1'b1, u[1:0]}], bg_d[{1'b0, u[1:0]}]};

////////////////////   TEXT   ////////////////////

wire [9:0] fg_i = {py[7:3], ~px2[7:3]};
wire [7:0] fg_t, fg_c, fg_d;
dpram #(10) fg_ram   (.clk(clk), .a_addr(ma), .a_din(md), .a_we(fg_we),   .a_dout(fg_q),   .b_addr(fg_i), .b_dout(fg_t));
dpram #(10) attr_ram (.clk(clk), .a_addr(ma), .a_din(md), .a_we(attr_we), .a_dout(attr_q), .b_addr(fg_i), .b_dout(fg_c));
wire [12:0] fg_a = {1'b0, fg_c[0], fg_t, py[2:0]} + {1'b0, px2[2], 11'd0};
rom #(13) fg_rom (.clk(clk), .we(rom_wr && rom_addr[18:13] == 6'h0B), .waddr(rom_addr[12:0]), .din(rom_data), .addr(fg_a), .dout(fg_d));
wire [1:0] fg_p = {fg_d[{1'b1, ~px2[1:0]}], fg_d[{1'b0, ~px2[1:0]}]};

////////////////////   SPRITES   ////////////////////

// 0-7F, four bytes each: 0 --MD-XYE  magnify, two tiles high, mirrored, on. 1 number, 2 line, 3 column
// 80-FF, one of four:    0 -CCC--NN  colour, number
reg [1:0] m0;
reg       m7;
always @(posedge clk) begin m0 <= ma[1:0]; m7 <= ma[7]; end
wire [7:0] spr_qq[0:3], spr_b[0:3], spr_c;
wire [4:0] spr_i;
reg        phase = 0;                // 0 reads bytes 0-3, 1 the colour
assign spr_q = spr_qq[m0];
genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : spr_rams
	dpram #(7) spr_ram (.clk(clk), .a_addr(ma[8:2]), .a_din(md), .a_we(spr_we && ma[1:0] == g), .a_dout(spr_qq[g]), .b_addr({1'b0, phase, spr_i}), .b_dout(spr_b[g]));
end endgenerate

reg        side = 0;                 // the line memory that is shown
reg  [5:0] n = 6'd32;
reg  [2:0] state = 0;
reg  [7:0] ly;
reg  [9:0] code;
reg  [3:0] row;
reg  [2:0] col;
reg        fx, tall, big, fy;
reg  [7:0] num;
reg  [6:0] sl;
reg  [8:0] sx;
reg  [3:0] k;
assign     spr_i = n[4:0];

// line of the sprite, from the first line of its lower tile
wire signed [9:0] d_low = $signed({2'b00, ly}) + $signed({2'b00, spr_b[2]}) - 10'sd232;
wire signed [9:0] d_top = spr_b[0][4] ? d_low + (spr_b[0][5] ? 10'sd32 : 10'sd16) : d_low;
wire        [9:0] high  = (spr_b[0][5] & spr_b[0][4]) ? 10'd64 : (spr_b[0][5] | spr_b[0][4]) ? 10'd32 : 10'd16;
wire              hit   = spr_b[0][0] && !d_top[9] && d_top < $signed(high);

wire              low   = big ? sl[5] : sl[4];             // the lower one of two tiles
wire        [3:0] line  = big ? sl[4:1] : sl[3:0];

wire [18:0] spr_w = rom_addr - 19'h18000;
wire  [7:0] spr_d[0:2];
wire [14:0] spr_a = {code, ~k[3], row};
generate for (g = 0; g < 3; g = g + 1) begin : spr_roms
	rom #(15) spr_rom (.clk(clk), .we(rom_wr && spr_w[18:15] == g), .waddr(spr_w[14:0]), .din(rom_data), .addr(spr_a), .dout(spr_d[g]));
end endgenerate

// second step: the ROMs answer one clock after k
reg        draw = 0;
reg  [7:0] draw_x;
reg  [2:0] draw_b;
wire [2:0] draw_p = {spr_d[0][draw_b], spr_d[1][draw_b], spr_d[2][draw_b]};
wire [8:0] at     = sx + (fx ? 4'd15 - k : k);

always @(posedge clk) begin
	draw <= 0;
	case (state)
		0: if (~n[5]) state <= 1;                       // the memory reads bytes 0-3
		1: begin
			{big, tall} <= spr_b[0][5:4]; fx <= spr_b[0][2]; fy <= spr_b[0][1];
			num <= spr_b[1]; sl <= d_top[6:0]; sx <= 9'd256 - spr_b[3];
			k   <= 0;
			if (hit) begin phase <= 1; state <= 2; end else begin n <= n + 1'd1; state <= 0; end
		end
		2: state <= 3;                                   // and the colour
		3: begin
			code  <= {spr_b[0][1:0], num} + (tall & (low ^ fy));
			col   <= spr_b[0][6:4];
			row   <= line ^ {4{fy}};
			phase <= 0; state <= 4;
		end
		default: begin
			draw <= ~at[8]; draw_x <= at[7:0]; draw_b <= ~k[2:0];
			k <= k + 1'd1;
			if (&k) begin n <= n + 1'd1; state <= 0; end
		end
	endcase
	if (line_end) begin
		side <= ~side; n <= 0; state <= 0; draw <= 0; phase <= 0;
		ly <= (y[7:0] + 8'd2) ^ {8{flip}};               // y is about to become y + 1, draw the line after that
	end
end

// the line that was shown is emptied pixel by pixel
wire       put = draw && (draw_p != 0);
wire [5:0] line_q[0:1];
generate for (g = 0; g < 2; g = g + 1) begin : lines
	wire shown = (side == g);
	rom #(8, 6) line_ram (.clk(clk), .we(shown ? ce_pix & shows2 : put), .waddr(shown ? px2 : draw_x),
		.din(shown ? 6'd0 : {col, draw_p}), .addr(px2), .dout(line_q[g]));
end endgenerate
wire [5:0] sp = line_q[side];

////////////////////   COLOUR   ////////////////////

reg  [7:0] color;
always @(posedge clk)
	color <= (fg_p != 0) ? {2'b11, fg_c[6:3], fg_p} : (sp[2:0] != 0) ? {2'b10, sp} : {2'b00, bg_color, bg_p};

wire [18:0] pal_w = rom_addr - 19'h48000;
wire  [2:0] pal[0:2];
generate for (g = 0; g < 3; g = g + 1) begin : proms
	rom #(8, 3) prom (.clk(clk), .we(rom_wr && pal_w[18:8] == g), .waddr(pal_w[7:0]), .din(rom_data[2:0]), .addr(color), .dout(pal[g]));
end endgenerate

always @(posedge clk) if (ce_pix) rgb <= {pal[0], pal[1], pal[2]};

endmodule
