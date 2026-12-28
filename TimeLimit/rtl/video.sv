//============================================================================
//  Chuo Time Limit / Progress, picture
//
//  From back to front:
//    background  64 x 32 characters, scrolls both ways, 16 colours
//    sprites     64 of 16 x 16 dots, four sets of 8 colours
//    foreground  32 x 32 characters, 16 colours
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
	input       [8:0] h,
	input       [8:0] v,
	input       [8:0] scroll_x,
	input       [7:0] scroll_y,

	// 0000 foreground (8 KB)  2000 background (8 KB)  4000 sprites (3 x 8 KB)
	// A000 colours (96 bytes)
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output      [9:0] fg_a,         // foreground characters
	input       [7:0] fg_q,
	output     [10:0] bg_a,         // background characters
	input       [7:0] bg_q,
	output      [7:0] obj_a,        // sprite list: y, code and flips, bank and colour, x
	input       [7:0] obj_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- ROMs

wire [11:0] fg_ra, bg_ra;
wire [12:0] ob_ra;
wire  [7:0] fg_lo, fg_hi, bg_lo, bg_hi, ob_2, ob_1, ob_0, pal_q;
reg   [6:0] pal_a;
dpram #(12) rom_fg_lo (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:12] == 4'h0)), .a_dout(), .b_addr(fg_ra), .b_dout(fg_lo));
dpram #(12) rom_fg_hi (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:12] == 4'h1)), .a_dout(), .b_addr(fg_ra), .b_dout(fg_hi));
dpram #(12) rom_bg_lo (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:12] == 4'h2)), .a_dout(), .b_addr(bg_ra), .b_dout(bg_lo));
dpram #(12) rom_bg_hi (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:12] == 4'h3)), .a_dout(), .b_addr(bg_ra), .b_dout(bg_hi));
dpram #(13) rom_ob_2  (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:13] == 3'd2)), .a_dout(), .b_addr(ob_ra), .b_dout(ob_2));
dpram #(13) rom_ob_1  (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:13] == 3'd3)), .a_dout(), .b_addr(ob_ra), .b_dout(ob_1));
dpram #(13) rom_ob_0  (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:13] == 3'd4)), .a_dout(), .b_addr(ob_ra), .b_dout(ob_0));
dpram #(7)  rom_pal   (.clk(clk), .a_addr(rom_addr[6:0]),  .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:7] == 9'h140)), .a_dout(), .b_addr(pal_a), .b_dout(pal_q));

// ---------------------------------------------------------------- the line to draw

wire       start  = (h == 0) & (div == 0);
wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
wire       draw   = (v_next < 9'd224);
wire       bank   = ~v[0];                         // half of the buffers being drawn
reg        flip_now = 0;
reg  [7:0] line = 0;                               // 16-239
always @(posedge clk) begin
	if (ce_pix && v == 9'd240) flip_now <= flip;
	// ready when the drawing of line v+1 starts
	if (ce_pix && h == 9'd383) line <= flip_now ? 8'd239 - v_draw[7:0] : 8'd16 + v_draw[7:0];
end
wire [8:0] v_draw = (v >= 9'd262) ? v - 9'd262 : v + 9'd2;

// ---------------------------------------------------------------- characters
// One dot per clock: character code, picture ROM, buffer.

reg        c0 = 0, c1 = 0, c2 = 0;
reg  [7:0] x0, x1, x2;
wire [8:0] bx = {1'b0, x0} + scroll_x;
wire [7:0] by = line + scroll_y;
reg  [2:0] bs1;
reg  [1:0] bs2, fs2;
assign fg_a  = {line[7:3], x0[7:3]};
assign bg_a  = {by[7:3], bx[8:3]};
assign fg_ra = {fg_q, line[2:0], x1[2]};
assign bg_ra = {bg_q, by[2:0], bs1[2]};
always @(posedge clk) begin
	if (start) begin c0 <= draw; x0 <= 0; end
	else if (c0) begin
		x0 <= x0 + 1'd1;
		if (&x0) c0 <= 0;
	end
	c1 <= c0; x1 <= x0; bs1 <= bx[2:0];
	c2 <= c1; x2 <= x1; bs2 <= bs1[1:0]; fs2 <= x1[1:0];
end
function [3:0] dots(input [7:0] lo, input [7:0] hi, input [1:0] s);
	dots = {lo[{1'b1, ~s}], lo[{1'b0, ~s}], hi[{1'b1, ~s}], hi[{1'b0, ~s}]};
endfunction
wire [3:0] fg_pen = dots(fg_lo, fg_hi, fs2);
wire [3:0] bg_pen = dots(bg_lo, bg_hi, bs2);

// ---------------------------------------------------------------- sprites
// Drawn from the last to the first, so the first one ends on top. A sprite
// that starts at the right edge is cut off there.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2;
reg  [1:0] state = S_IDLE;
reg  [5:0] n;
reg  [2:0] step;
reg  [7:0] code_q;                                 // flip y, flip x, code
reg  [7:0] attr_q;
reg  [7:0] sx;
reg  [3:0] row, dot;
assign obj_a = {n, step[1:0]};
wire [8:0] sum  = {1'b0, line} + {1'b0, obj_q};    // the sprite covers the lines 240-y to 255-y
wire [3:0] col  = dot ^ {4{code_q[6]}};
wire [3:0] rowf = row ^ {4{code_q[7]}};
assign ob_ra = {attr_q[6], attr_q[7], code_q[5:0], rowf[3], col[3], rowf[2:0]};

reg        o1 = 0;
reg  [2:0] px1;
reg  [8:0] ox1;
reg  [1:0] oc1;
always @(posedge clk) begin
	o1 <= 0;
	case (state)
	S_READ: begin
		step <= step + 1'd1;
		case (step)
			3'd1: begin
				row <= sum[3:0];
				if (sum[8:4] != 5'b01111) begin
					step  <= 0;
					n     <= n - 1'd1;
					if (n == 0) state <= S_IDLE;
				end
			end
			3'd2: code_q <= obj_q;
			3'd3: attr_q <= obj_q;
			3'd4: begin sx <= obj_q; dot <= 0; state <= S_DRAW; end
			default: ;
		endcase
	end
	S_DRAW: begin
		o1  <= 1;
		dot <= dot + 1'd1;
		if (&dot) begin
			step  <= 0;
			n     <= n - 1'd1;
			state <= (n == 0) ? S_IDLE : S_READ;
		end
	end
	default: ;
	endcase
	px1 <= ~col[2:0];
	ox1 <= {1'b0, sx} + {5'd0, dot};
	oc1 <= attr_q[1:0];
	if (start) begin n <= 6'd63; step <= 0; state <= draw ? S_READ : S_IDLE; end
end
wire [2:0] ob_pen = {ob_2[px1], ob_1[px1], ob_0[px1]};
wire       ob_we  = o1 & ~ox1[8] & (ob_pen != 0);

// ---------------------------------------------------------------- line buffers
// The half being shown is cleared behind the beam (sprites only, the
// characters always fill the line).

wire [7:0] show_x = h[7:0] ^ {8{flip_now}};
wire       show   = v[0];
wire       wipe   = (div == 3'd4) & ~h[8];
wire [7:0] chr_b;
wire [4:0] obj0_b, obj1_b;
dpram #(9) chr_buf
(
	.clk(clk),
	.a_addr({bank, x2}), .a_din({fg_pen, bg_pen}), .a_we(c2), .a_dout(),
	.b_addr({show, show_x}), .b_dout(chr_b)
);
dpram #(8, 5) obj_buf0
(
	.clk(clk),
	.a_addr(show ? ox1[7:0] : show_x), .a_din(show ? {oc1, ob_pen} : 5'd0), .a_we(show ? ob_we : wipe), .a_dout(),
	.b_addr(show_x), .b_dout(obj0_b)
);
dpram #(8, 5) obj_buf1
(
	.clk(clk),
	.a_addr(show ? show_x : ox1[7:0]), .a_din(show ? 5'd0 : {oc1, ob_pen}), .a_we(show ? wipe : ob_we), .a_dout(),
	.b_addr(show_x), .b_dout(obj1_b)
);

// ---------------------------------------------------------------- colours
// Colour PROMs: 00 background, 20 foreground, 40 sprites

wire [4:0] obj_b = show ? obj1_b : obj0_b;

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
	if (div == 3'd2) pal_a <= (chr_b[7:4] != 0) ? {3'b010, chr_b[7:4]} :
	                          (obj_b[2:0] != 0) ? {2'b10, obj_b} : {3'b000, chr_b[3:0]};
	if (div == 3'd5) rgb <= {level3(pal_q[2:0]), level3(pal_q[5:3]), level2(pal_q[7:6])};
end

endmodule
