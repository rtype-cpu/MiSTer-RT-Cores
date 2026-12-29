//============================================================================
//  Samurai Nihon-Ichi boards, picture
//
//  From back to front: one background colour, a scrolling layer of 32 x 32
//  tiles, 32 sprites of 32 x 32 dots and a layer of 32 x 32 characters whose
//  columns can each be moved up and down. Everything has 3 bits per dot, and
//  dot value 0 is see-through.
//  VS Gong Fight's older board has the characters at the back, all in one
//  colour set, and 16 sprites in front of them.
//
//  The tile layers are read while they are shown. The sprites of a line are
//  drawn into a line buffer during the line before it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,          // 0 is the first clock of a dot, 7 the last
	input             gong,         // VS Gong Fight board
	input             big,          // Mission 660 board: more tiles and characters
	input             flip,         // turn the picture by 180 degrees
	input       [8:0] h,            // 0-255 is the picture
	input       [8:0] v,            // 0-223 is the picture

	input       [7:0] scroll_x,
	input       [7:0] scroll_y,
	input       [7:0] back_colour,
	input       [1:0] chr_bank,
	input       [4:0] chr_colour,   // VS Gong Fight

	input             rom_wr,       // 14000 PROMs, 20000 tiles, 30000 sprites, 40000 characters
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	output      [9:0] chr_a,        // characters
	input       [7:0] chr_q,
	output      [9:0] col_a,        // scroll and colour of each column
	input       [7:0] col_q,
	output     [10:0] bg_a,         // tiles
	input       [7:0] bg_q,
	output      [9:0] obj_a,        // sprites
	input       [7:0] obj_q,

	output     [23:0] rgb           // stable at the end of the dot, one dot late
);

// ---------------------------------------------------------------- picture ROMs, one memory per bit

reg  [13:0] tile_ra, spr_ra;
reg  [12:0] chr_ra;
wire [23:0] tile_rq, spr_rq, chr_rq;
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : plane
	dpram #(14) tile_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[18:14] == 5'd8  + i)), .a_dout(), .b_addr(tile_ra), .b_dout(tile_rq[i*8 +: 8]));
	dpram #(14) spr_rom  (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[18:14] == 5'd12 + i)), .a_dout(), .b_addr(spr_ra),  .b_dout(spr_rq[i*8 +: 8]));
	dpram #(13) chr_rom  (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[18:13] == 6'd32 + i)), .a_dout(), .b_addr(chr_ra),  .b_dout(chr_rq[i*8 +: 8]));
end endgenerate

function [2:0] dot3(input [23:0] q, input [2:0] x);
	dot3 = {q[{2'd2, ~x}], q[{2'd1, ~x}], q[{2'd0, ~x}]};
endfunction

// ---------------------------------------------------------------- place in the picture, before turning

reg        turn = 0;
always @(posedge clk) if (ce_pix && v == 9'd240) turn <= flip;

wire [7:0] line_v = v[7:0] + 8'd16;                       // the board counts the picture from line 16
wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
wire [7:0] line_n = v_next[7:0] + 8'd16;
wire [7:0] x = h[7:0]  ^ {8{turn}};
wire [7:0] y = line_v ^ {8{turn}};

// ---------------------------------------------------------------- tiles and characters, 8 clocks per dot

wire [7:0] bg_x = x + scroll_x;
wire [7:0] bg_y = y + scroll_y;
reg  [7:0] col_y, bg_code, bg_attr;
reg  [4:0] col_ink;
reg  [2:0] bg_pen, chr_pen;

assign col_a = {4'd0, x[7:3], (div != 3'd0)};
assign bg_a  = {bg_y[7:3], bg_x[7:3], (div != 3'd0)};
wire [7:0] chr_y = gong ? y : col_y;
assign chr_a = {chr_y[7:3], x[7:3]};

always @(posedge clk) begin
	tile_ra <= {big & bg_attr[5], bg_attr[7:6], bg_code, bg_y[2:0]};
	chr_ra  <= {big & chr_bank[1], chr_bank[0], chr_q, chr_y[2:0]};
	case (div)
		3'd1: begin col_y <= y + col_q; bg_code <= bg_q; end
		3'd2: begin col_ink <= col_q[4:0]; bg_attr <= bg_q; end
		// 3: character code and tile address, 4: character address and tile, 5: character
		3'd5: bg_pen  <= dot3(tile_rq, bg_x[2:0]);
		default: ;
	endcase
end
always @(*) chr_pen = dot3(chr_rq, x[2:0]);

// ---------------------------------------------------------------- sprites
// Four bytes each: y, code and flip, colour, x. The first of the list ends on top.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2, S_NEXT = 2'd3;
reg  [1:0] state = S_IDLE;
reg  [4:0] obj_n;
reg  [2:0] step;
reg  [7:0] down, code;
reg  [4:0] ink;
reg  [8:0] left;
reg  [7:0] line;                                           // of the picture before turning
reg  [4:0] dot;
wire       start = (h == 0) && (div == 0);

assign obj_a = {3'd0, obj_n, step[1:0]};
wire [4:0] row = down[4:0] ^ {5{code[7]}};
always @(*) spr_ra = {code[6:0], row[4:3], dot[4:3], row[2:0]};

reg        w1 = 0;
reg  [2:0] sub1;
reg  [8:0] x1;
wire [2:0] pen1 = dot3(spr_rq, sub1);

always @(posedge clk) begin
	w1 <= 0;
	case (state)
	S_READ: begin
		step <= step + 1'd1;
		case (step)
			3'd1: down <= line + obj_q - 8'd240;           // top line is 240 - y
			3'd2: begin code <= obj_q; if (down[7:5] != 0) state <= S_NEXT; end
			3'd3: ink  <= obj_q[4:0];
			3'd4: begin left <= {1'b0, obj_q} - 9'd16; dot <= 0; state <= S_DRAW; end
			default: ;
		endcase
	end
	S_DRAW: begin
		w1   <= 1;
		sub1 <= dot[2:0];
		x1   <= left + dot;
		dot  <= dot + 1'd1;
		if (&dot) state <= S_NEXT;
	end
	S_NEXT: begin                                          // one clock for the last dot
		step  <= 0;
		obj_n <= obj_n - 1'd1;
		state <= (obj_n == 0) ? S_IDLE : S_READ;
	end
	default: ;
	endcase

	if (start) begin
		line  <= line_n ^ {8{turn}};
		obj_n <= gong ? 5'd15 : 5'd31;
		step  <= 0;
		state <= (v_next < 9'd224) ? S_READ : S_IDLE;
	end
end

// Two line buffers: one is drawn while the other is shown and wiped behind the beam.
wire       obj_we = w1 & ~x1[8] & (pen1 != 0);
wire       wipe   = (div == 3'd7) & ~h[8];
wire       shown  = v[0];
wire [8:0] buf0_q, buf1_q;
dpram #(8, 9) line_buf0
(
	.clk(clk), .a_addr(shown ? x1[7:0] : x), .a_din(shown ? {1'b1, ink, pen1} : 9'd0), .a_we(shown ? obj_we : wipe), .a_dout(),
	.b_addr(x), .b_dout(buf0_q)
);
dpram #(8, 9) line_buf1
(
	.clk(clk), .a_addr(shown ? x : x1[7:0]), .a_din(shown ? 9'd0 : {1'b1, ink, pen1}), .a_we(shown ? wipe : obj_we), .a_dout(),
	.b_addr(x), .b_dout(buf1_q)
);
wire [8:0] obj_dot = shown ? buf1_q : buf0_q;

// ---------------------------------------------------------------- order and colours

reg  [7:0] pen;
always @(posedge clk) if (div == 3'd6) begin
	if (gong)              pen <= obj_dot[8] ? obj_dot[7:0] : {chr_colour, chr_pen};
	else if (chr_pen != 0) pen <= {col_ink, chr_pen};
	else if (obj_dot[8])   pen <= obj_dot[7:0];
	else if (bg_pen != 0)  pen <= {bg_attr[4:0], bg_pen};
	else                   pen <= back_colour;
end

wire       prom_wr = rom_wr & (rom_addr[18:10] == 9'h050);
wire [3:0] red, green, blue;
dpram #(8, 4) prom_red   (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr & (rom_addr[9:8] == 2'd0)), .a_dout(), .b_addr(pen), .b_dout(red));
dpram #(8, 4) prom_green (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr & (rom_addr[9:8] == 2'd1)), .a_dout(), .b_addr(pen), .b_dout(green));
dpram #(8, 4) prom_blue  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr & (rom_addr[9:8] == 2'd2)), .a_dout(), .b_addr(pen), .b_dout(blue));
assign rgb = {level(red), level(green), level(blue)};

// four resistors per colour, values as in MAME
function [7:0] level(input [3:0] c);
	level = (c[0] ? 8'h0E : 8'h00) + (c[1] ? 8'h1F : 8'h00) + (c[2] ? 8'h43 : 8'h00) + (c[3] ? 8'h8F : 8'h00);
endfunction

endmodule
