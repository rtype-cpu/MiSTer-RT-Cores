//============================================================================
//  Mighty Guy video: a scrolling 64 x 32 tile layer, 64 sprites of 16 x 16
//  pixels, and a fixed 32 x 32 text layer on top.
//
//  Everything is named the way the monitor scans. The player sees the picture
//  turned by 90 degrees.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video #(parameter [8:0] VT = 9'd263, parameter MAME_PRIORITY = 0)
(
	input             clk,
	input             ce_pix,      // one of 8 clocks

	input       [8:0] h,
	input       [8:0] v,
	input             flip,
	input       [8:0] scroll_x,
	input       [7:0] scroll_y,
	input       [1:0] bank,        // pictures 80-ff of the sprites

	// processor
	input      [11:0] a,
	input       [7:0] din,
	input             bg_we,       // d000-dfff
	input             obj_we,      // e000-e0ff
	input             fg_we,       // f000-f3ff
	output      [7:0] bg_q,

	// ROM loading
	input      [14:0] rom_addr,
	input       [7:0] rom_data,
	input             tile_wr, char_wr,
	input       [1:0] obj0_wr, obj1_wr,    // second, first ROM: pictures 0-7f, the others
	input       [4:0] pal_wr,              // sprite table, tile table, blue, green, red

	output reg [11:0] rgb          // one pixel after h
);

////////////////////   BACKGROUND   ////////////////////

wire [7:0] hf = h[7:0] ^ {8{flip}};
wire [7:0] vf = v[7:0] ^ {8{flip}};

wire [8:0] bx = {1'b0, hf} + scroll_x;
wire [7:0] by = vf + scroll_y;

// Tile number and colour in two halves, so that both can be read at once.
// The position is steady for 8 clocks: number, pixels, colour table, palette
wire [7:0] bg_q0, bg_q1, tile, attr, tile_d;
reg        a11;
always @(posedge clk) a11 <= a[11];
assign bg_q = a11 ? bg_q1 : bg_q0;
dpram #(11) bg_ram0 (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(bg_we & ~a[11]), .a_dout(bg_q0), .b_addr({by[7:3], bx[8:3]}), .b_dout(tile));
dpram #(11) bg_ram1 (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(bg_we &  a[11]), .a_dout(bg_q1), .b_addr({by[7:3], bx[8:3]}), .b_dout(attr));

rom #(15) tile_rom (.clk(clk), .we(tile_wr), .waddr(rom_addr), .din(rom_data), .addr({attr[1:0], tile, by[2:0], bx[2:1]}), .dout(tile_d));
wire [3:0] tile_px = bx[0] ? tile_d[7:4] : tile_d[3:0];

wire [3:0] bg_c;
rom #(8, 4) tile_table (.clk(clk), .we(pal_wr[3]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr({3'd0, attr[4], tile_px}), .dout(bg_c));

////////////////////   TEXT   ////////////////////

wire [7:0] char, char_d;
rom #(10) fg_ram   (.clk(clk), .we(fg_we), .waddr(a[9:0]), .din(din), .addr({vf[7:3], hf[7:3]}), .dout(char));
rom #(13) char_rom (.clk(clk), .we(char_wr), .waddr(rom_addr[12:0]), .din(rom_data), .addr({char, vf[2:0], hf[2:1]}), .dout(char_d));
wire [3:0] fg_c = hf[0] ? char_d[7:4] : char_d[3:0];

////////////////////   SPRITES   ////////////////////

// While a line is shown, the next one is put together in the other half of the
// line buffer. The half that was shown is cleared behind the beam. Of two
// sprites in one place the later one in memory is seen. Sprites are placed in
// the unturned picture; the turned one is its exact opposite.
//
// 0: F0 - first line   1: picture   2: colour, flip Y, flip X, 9th bit of X   3: first column + 80
reg  [7:0] line;                   // the line that is being put together
reg        half = 0;               // the half that is shown
reg  [5:0] n;
reg  [2:0] st = 3'd7;              // 0-4 read and test, 6 draw, 7 done
reg  [7:0] sc, sa;
reg  [9:0] sx;
reg  [3:0] row, col;
reg        hit;

wire [7:0] obj;
rom #(8) obj_ram (.clk(clk), .we(obj_we), .waddr(a[7:0]), .din(din), .addr({n, st[1:0]}), .dout(obj));

wire [7:0] line_f = line ^ {8{flip}};
wire [8:0] dy = {1'b0, line_f} - (9'd240 - {1'b0, obj});

wire [3:0] gx = col ^ {4{sa[2]}};
wire [3:0] gy = row ^ {4{sa[3]}};
wire [7:0] s0a, s0b, s1a, s1b;     // columns 0, 1 of 4 in the second ROMs, 2, 3 in the first
wire [12:0] ga = {sc[6:0], gy, gx[3:2]};
rom #(13) obj_rom0a (.clk(clk), .we(obj0_wr[0]), .waddr(rom_addr[12:0]), .din(rom_data), .addr(ga), .dout(s0a));
rom #(13) obj_rom0b (.clk(clk), .we(obj0_wr[1]), .waddr(rom_addr[12:0]), .din(rom_data), .addr(ga), .dout(s0b));
rom #(15) obj_rom1a (.clk(clk), .we(obj1_wr[0]), .waddr(rom_addr), .din(rom_data), .addr({bank, ga}), .dout(s1a));
rom #(15) obj_rom1b (.clk(clk), .we(obj1_wr[1]), .waddr(rom_addr), .din(rom_data), .addr({bank, ga}), .dout(s1b));

// pixel: ROM, colour table, line buffer
reg  [1:0] gx1;
reg        hi1, draw1 = 0, draw2 = 0;
reg  [3:0] col1;
reg  [9:0] x1, x2;
wire [7:0] sd = hi1 ? (gx1[1] ? s1a : s1b) : (gx1[1] ? s0a : s0b);
wire [3:0] spr_px = gx1[0] ? sd[7:4] : sd[3:0];
wire [3:0] spr_c;
rom #(8, 4) obj_table (.clk(clk), .we(pal_wr[4]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr({col1, spr_px}), .dout(spr_c));

wire start = ce_pix && (h == 9'd256);

always @(posedge clk) begin
	draw1 <= 0;
	case (st)
		3'd0: st <= 3'd1;
		3'd1: begin hit <= (dy[8:4] == 0); row <= dy[3:0]; st <= 3'd2; end   // byte 0 is there
		3'd2: begin sc <= obj; st <= 3'd3; end
		3'd3: begin sa <= obj; st <= 3'd4; end
		3'd4: begin sx <= {1'b0, sa[0], obj} - 10'h080; col <= 0; st <= 3'd6; end
		3'd6: begin
			gx1 <= gx[1:0]; hi1 <= sc[7]; col1 <= sa[7:4];
			x1 <= sx + col;
			draw1 <= hit;
			col <= col + 1'd1;
			if (col == 4'd15 || !hit) begin n <= n + 1'd1; st <= (n == 6'd63) ? 3'd7 : 3'd0; end
		end
		default: ;
	endcase
	x2 <= x1; draw2 <= draw1;
	// v has just been shown and v + 1 is ready, so this is the one after that
	if (start) begin
		half <= ~half;
		line <= (v == VT - 9'd2) ? 8'd0 : (v == VT - 9'd1) ? 8'd1 : v[7:0] + 8'd2;
		n <= 0;
		st <= 0;
	end
end

wire       draw_we = draw2 && (spr_c != 4'hF) && (x2[9:8] == 0);
wire [7:0] draw_x  = x2[7:0] ^ {8{flip}};

reg  [3:0] lb0[0:255];
reg  [3:0] lb1[0:255];
reg  [3:0] lb0_q, lb1_q;
wire       clear = ce_pix & ~h[8];
wire [7:0] a0 = half ? draw_x : h[7:0];
wire [7:0] a1 = half ? h[7:0] : draw_x;
wire [3:0] d0 = half ? spr_c : 4'hF;
wire [3:0] d1 = half ? 4'hF : spr_c;
always @(posedge clk) begin
	if (half ? draw_we : clear) lb0[a0] <= d0;
	lb0_q <= lb0[a0];
end
always @(posedge clk) begin
	if (half ? clear : draw_we) lb1[a1] <= d1;
	lb1_q <= lb1[a1];
end
wire [3:0] obj_c = half ? lb1_q : lb0_q;

////////////////////   COLOURS   ////////////////////

// A tile with bit 7 of its colour byte set covers the sprites where its colour
// (after the table) is one of the last four. MAME leaves out the second half of
// the table, which has only one such entry.
wire bg_front = attr[7] && (bg_c[3:2] == 2'b11) && !(MAME_PRIORITY && attr[4]);

reg [7:0] pen;
always @(posedge clk)
	if (fg_c != 4'hF)                     pen <= {4'h0, fg_c};
	else if (obj_c != 4'hF && !bg_front)  pen <= {4'h8, obj_c};
	else                                  pen <= {2'b11, attr[3:2], bg_c};

wire [11:0] pal_q;
rom #(8, 4) red   (.clk(clk), .we(pal_wr[0]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr(pen), .dout(pal_q[11:8]));
rom #(8, 4) green (.clk(clk), .we(pal_wr[1]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr(pen), .dout(pal_q[7:4]));
rom #(8, 4) blue  (.clk(clk), .we(pal_wr[2]), .waddr(rom_addr[7:0]), .din(rom_data[3:0]), .addr(pen), .dout(pal_q[3:0]));

always @(posedge clk) if (ce_pix) rgb <= pal_q;

endmodule
