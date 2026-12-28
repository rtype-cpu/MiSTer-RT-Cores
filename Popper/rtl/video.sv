//============================================================================
//  Omori Popper, picture
//
//  One layer of 48 x 32 characters. Dots without a colour show the background
//  colour of the character. Sprites are 16 x 16 dots and lie behind the
//  characters that have the priority bit.
//
//  The sprite memory holds 32 sprites for each strip of 16 lines, and only
//  those are looked at while the strip is drawn. The program puts a sprite that
//  moves from strip to strip into three strips at a time.
//
//  Every line is drawn into line buffers while the line before it is shown.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,          // 0 is the first clock of a dot
	input             flip,         // turn the picture by 180 degrees
	input             back,         // background colours: 1 is 0-7, 0 is 8-15
	input             page,         // character set
	input       [8:0] h,
	input       [8:0] v,

	// 0000 characters (8 KB)  2000 sprites (2 x 8 KB)  6000 colours (64 bytes)
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	output     [10:0] chr_a,        // characters and their colours
	input       [7:0] chr_q,
	input       [7:0] attr_q,
	output     [10:0] obj_a,        // sprites: y, code, flips and colour, x
	input       [7:0] obj_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- ROMs

wire [12:0] chr_ra, ob_ra;
wire  [7:0] chr_rq, ob_1, ob_0, pal_q;
reg   [5:0] pal_a;
dpram #(13) rom_chr  (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[14:13] == 2'd0)), .a_dout(), .b_addr(chr_ra), .b_dout(chr_rq));
dpram #(13) rom_ob_1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[14:13] == 2'd1)), .a_dout(), .b_addr(ob_ra),  .b_dout(ob_1));
dpram #(13) rom_ob_0 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[14:13] == 2'd2)), .a_dout(), .b_addr(ob_ra),  .b_dout(ob_0));
dpram #(6)  rom_pal  (.clk(clk), .a_addr(rom_addr[5:0]),  .a_din(rom_data), .a_we(rom_wr & (rom_addr[14:13] == 2'd3)), .a_dout(), .b_addr(pal_a),  .b_dout(pal_q));

// ---------------------------------------------------------------- the line to draw
// The board counts the lines of the picture from 16 to 239 and its dots from
// 48 to 327.

wire       start  = (h == 0) & (div == 0);
wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
wire       draw   = (v_next < 9'd224);
wire       bank   = ~v[0];                         // half of the buffers being drawn
reg        flip_now = 0;
reg  [7:0] line = 0;
wire [8:0] v_draw = (v >= 9'd262) ? v - 9'd262 : v + 9'd2;
always @(posedge clk) begin
	if (ce_pix && v == 9'd240) flip_now <= flip;
	// ready when the drawing of line v+1 starts
	if (ce_pix && h == 9'd383) line <= flip_now ? 8'd239 - v_draw[7:0] : 8'd16 + v_draw[7:0];
end

// ---------------------------------------------------------------- characters
// One dot per clock: character, picture ROM, buffer. The memories start at the
// character in column 0; the program keeps other data in front of it.

reg        c0 = 0, c1 = 0, c2 = 0;
reg  [8:0] x0, x1, x2;
wire [8:0] bx = flip_now ? 9'd327 - x0 : 9'd48 + x0;
reg  [2:0] bs1;
reg  [1:0] bs2;
reg  [7:0] at2;
assign chr_a  = 11'h100 + {bx[8:3], line[7:3]};
assign chr_ra = {page, chr_q, line[2:0], ~bs1[2]};
always @(posedge clk) begin
	if (start) begin c0 <= draw; x0 <= 0; end
	else if (c0) begin
		x0 <= x0 + 1'd1;
		if (x0 == 9'd279) c0 <= 0;
	end
	c1 <= c0; x1 <= x0; bs1 <= bx[2:0];
	c2 <= c1; x2 <= x1; bs2 <= bs1[1:0]; at2 <= attr_q;
end
wire [1:0] chr_pen   = {chr_rq[{1'b1, ~bs2}], chr_rq[{1'b0, ~bs2}]};
wire [5:0] chr_col   = (chr_pen != 0) ? {at2[3:0], chr_pen} : {~back, at2[6:4], 2'b00};
wire       chr_front = at2[7] & ((chr_pen != 0) | (at2[6:4] != 0));

// ---------------------------------------------------------------- sprites
// Drawn from the first to the last, so the last one ends on top.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2;
reg  [1:0] state = S_IDLE;
reg  [4:0] n;
reg  [2:0] step;
reg  [7:0] code_q, oat_q;
reg  [8:0] sx;
reg  [3:0] row, dot;
assign obj_a = {line[7:4], n, step[1:0]};
// in a turned picture the comparison is two lines further, and the program
// writes other positions
wire [7:0] sum = line + obj_q + {6'd0, flip_now, 1'b0};
wire [3:0] col = dot ^ {4{oat_q[6] ^ flip_now}};
assign ob_ra = {code_q, row ^ {4{oat_q[7]}}, ~col[3]};

reg        o1 = 0;
reg  [2:0] px1;
reg  [8:0] ox1;
always @(posedge clk) begin
	o1 <= 0;
	case (state)
	S_READ: begin
		step <= step + 1'd1;
		case (step)
			3'd1: begin
				row <= sum[3:0];
				if (sum[7:4] != 4'd15) begin
					step <= 0;
					n    <= n + 1'd1;
					if (&n) state <= S_IDLE;
				end
			end
			3'd2: code_q <= obj_q;
			3'd3: oat_q  <= obj_q;
			3'd4: begin sx <= flip_now ? 9'd248 - obj_q : 9'd16 + obj_q; dot <= 0; state <= S_DRAW; end
			default: ;
		endcase
	end
	S_DRAW: begin
		o1  <= 1;
		dot <= dot + 1'd1;
		if (&dot) begin
			step  <= 0;
			n     <= n + 1'd1;
			state <= (&n) ? S_IDLE : S_READ;
		end
	end
	default: ;
	endcase
	px1 <= ~col[2:0];
	ox1 <= sx + {5'd0, dot};
	if (start) begin n <= 0; step <= 0; state <= draw ? S_READ : S_IDLE; end
end
wire [1:0] ob_pen = {ob_1[px1], ob_0[px1]};
wire       ob_we  = o1 & (ox1 < 9'd280) & (ob_pen != 0);

// ---------------------------------------------------------------- line buffers
// The half being shown is cleared behind the beam (sprites only, the
// characters always fill the line).

wire       show = v[0];
wire       wipe = (div == 3'd4) & (h < 9'd280);
wire [6:0] chr_b;
wire [5:0] obj0_b, obj1_b;
dpram #(10, 7) chr_buf
(
	.clk(clk),
	.a_addr({bank, x2}), .a_din({chr_front, chr_col}), .a_we(c2), .a_dout(),
	.b_addr({show, h}), .b_dout(chr_b)
);
dpram #(9, 6) obj_buf0
(
	.clk(clk),
	.a_addr(show ? ox1 : h), .a_din(show ? {oat_q[3:0], ob_pen} : 6'd0), .a_we(show ? ob_we : wipe), .a_dout(),
	.b_addr(h), .b_dout(obj0_b)
);
dpram #(9, 6) obj_buf1
(
	.clk(clk),
	.a_addr(show ? h : ox1), .a_din(show ? 6'd0 : {oat_q[3:0], ob_pen}), .a_we(show ? wipe : ob_we), .a_dout(),
	.b_addr(h), .b_dout(obj1_b)
);

// ---------------------------------------------------------------- colours

wire [5:0] obj_b = show ? obj1_b : obj0_b;

// 1 kohm, 470 ohm and 220 ohm
function [7:0] level3(input [2:0] c);
	case (c)
		3'd0: level3 = 8'd0;
		3'd1: level3 = 8'd33;
		3'd2: level3 = 8'd71;
		3'd3: level3 = 8'd104;
		3'd4: level3 = 8'd151;
		3'd5: level3 = 8'd184;
		3'd6: level3 = 8'd222;
		3'd7: level3 = 8'd255;
	endcase
endfunction
// 470 ohm and 220 ohm
function [7:0] level2(input [1:0] c);
	case (c)
		2'd0: level2 = 8'd0;
		2'd1: level2 = 8'd81;
		2'd2: level2 = 8'd174;
		2'd3: level2 = 8'd255;
	endcase
endfunction

always @(posedge clk) begin
	if (div == 3'd2) pal_a <= (obj_b[1:0] != 0 && !chr_b[6]) ? obj_b : chr_b[5:0];
	if (div == 3'd5) rgb <= {level3(pal_q[2:0]), level3(pal_q[5:3]), level2(pal_q[7:6])};
end

endmodule
