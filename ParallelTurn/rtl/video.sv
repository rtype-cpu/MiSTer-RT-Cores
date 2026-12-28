//============================================================================
//  Jaleco Parallel Turn, picture
//
//  From back to front:
//    one colour
//    background  8 pictures of 32 x 32 characters from a ROM, scrolls sideways
//    sprites     32 of 32 x 32 dots
//    foreground  32 x 32 characters
//  All have 8 colours, colour 0 is transparent.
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
	input       [8:0] v_last,
	input       [7:0] scroll,
	input       [2:0] page,         // background picture
	input       [4:0] bg_pal,
	input       [4:0] fg_pal,
	input       [7:0] bg_color,
	input             bg_bank,
	input             fg_bank,

	// 09000 foreground (3 x 4 KB)  0C000 background (3 x 4 KB)
	// 0F000 colours (red, green, blue, 256 bytes each)
	// 10000 background characters (8 KB)  12000 sprites (3 x 8 KB)
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	output      [9:0] fg_a,         // foreground characters
	input       [7:0] fg_q,
	output      [7:0] obj_a,        // sprite list: y, code and flips, colour, x
	input       [7:0] obj_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- ROMs

wire [11:0] fg_ra, bg_ra;
wire [12:0] ob_ra, map_a;
wire  [7:0] fg_2, fg_1, fg_0, bg_2, bg_1, bg_0, ob_2, ob_1, ob_0, map_q;
wire  [3:0] red_q, grn_q, blu_q;
reg   [7:0] pal_a;
`define ROM(name, bits, width, sel, addr, q) \
dpram #(bits, width) name (.clk(clk), .a_addr(rom_addr[bits-1:0]), .a_din(rom_data[width-1:0]), .a_we(rom_wr & (sel)), .a_dout(), .b_addr(addr), .b_dout(q));
`ROM(rom_fg_2, 12, 8, rom_addr[16:12] == 5'h09, fg_ra, fg_2)
`ROM(rom_fg_1, 12, 8, rom_addr[16:12] == 5'h0A, fg_ra, fg_1)
`ROM(rom_fg_0, 12, 8, rom_addr[16:12] == 5'h0B, fg_ra, fg_0)
`ROM(rom_bg_2, 12, 8, rom_addr[16:12] == 5'h0C, bg_ra, bg_2)
`ROM(rom_bg_1, 12, 8, rom_addr[16:12] == 5'h0D, bg_ra, bg_1)
`ROM(rom_bg_0, 12, 8, rom_addr[16:12] == 5'h0E, bg_ra, bg_0)
`ROM(rom_red,   8, 4, rom_addr[16:8]  == 9'h0F0, pal_a, red_q)
`ROM(rom_grn,   8, 4, rom_addr[16:8]  == 9'h0F1, pal_a, grn_q)
`ROM(rom_blu,   8, 4, rom_addr[16:8]  == 9'h0F2, pal_a, blu_q)
`ROM(rom_map,  13, 8, rom_addr[16:13] == 4'h8, map_a, map_q)
`ROM(rom_ob_2, 13, 8, rom_addr[16:13] == 4'h9, ob_ra, ob_2)
`ROM(rom_ob_1, 13, 8, rom_addr[16:13] == 4'hA, ob_ra, ob_1)
`ROM(rom_ob_0, 13, 8, rom_addr[16:13] == 4'hB, ob_ra, ob_0)

// ---------------------------------------------------------------- the line to draw

wire       start  = (h == 0) & (div == 0);
wire [8:0] v_next = (v == v_last) ? 9'd0 : v + 1'd1;
wire       draw   = (v_next < 9'd224);
wire       bank   = ~v[0];                         // half of the buffers being drawn
reg        flip_now = 0;
reg  [7:0] line = 0;                               // 16-239
always @(posedge clk) begin
	if (ce_pix && v == 9'd240) flip_now <= flip;
	// ready when the drawing of line v+1 starts
	if (ce_pix && h == 9'd383) line <= flip_now ? 8'd239 - v_draw[7:0] : 8'd16 + v_draw[7:0];
end
wire [8:0] v_draw = (v == v_last) ? 9'd1 : (v == v_last - 1'd1) ? 9'd0 : v + 9'd2;

// ---------------------------------------------------------------- characters
// One dot per clock: character code, picture ROM, buffer.

reg        c0 = 0, c1 = 0, c2 = 0;
reg  [7:0] x0, x1, x2;
wire [7:0] bx = x0 + scroll;
reg  [2:0] bs1, bs2, fs2;
assign fg_a  = {line[7:3], x0[7:3]};
assign map_a = {page, line[7:3], bx[7:3]};
assign fg_ra = {fg_bank, fg_q[7], fg_q[5], fg_q[6], fg_q[4:0], line[2:0]};   // two address lines are swapped
assign bg_ra = {bg_bank, map_q, line[2:0]};
always @(posedge clk) begin
	if (start) begin c0 <= draw; x0 <= 0; end
	else if (c0) begin
		x0 <= x0 + 1'd1;
		if (&x0) c0 <= 0;
	end
	c1 <= c0; x1 <= x0; bs1 <= ~bx[2:0];
	c2 <= c1; x2 <= x1; bs2 <= bs1; fs2 <= ~x1[2:0];
end
wire [2:0] fg_pen = {fg_2[fs2], fg_1[fs2], fg_0[fs2]};
wire [2:0] bg_pen = {bg_2[bs2], bg_1[bs2], bg_0[bs2]};

// ---------------------------------------------------------------- sprites
// Drawn from the last to the first, so the first one ends on top. A sprite
// that crosses the left or right edge is cut off there.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2;
reg  [1:0] state = S_IDLE;
reg  [4:0] n;
reg  [2:0] step;
reg  [7:0] code_q;                                 // flip y, flip x, code
reg  [4:0] col_q;
reg  [7:0] sx;
reg  [4:0] row, dot;
assign obj_a = {1'b0, n, step[1:0]};
wire [9:0] sum  = {2'd0, line} + {2'd0, obj_q} + 10'd16;   // the sprite covers the lines 240-y to 271-y
wire [4:0] colx = dot ^ {5{code_q[6]}};
wire [4:0] rowf = row ^ {5{code_q[7]}};
assign ob_ra = {code_q[5:0], rowf[4:3], colx[4:3], rowf[2:0]};

reg        o1 = 0;
reg  [2:0] px1;
reg  [9:0] ox1;
always @(posedge clk) begin
	o1 <= 0;
	case (state)
	S_READ: begin
		step <= step + 1'd1;
		case (step)
			3'd1: begin
				row <= sum[4:0];
				if (sum[9:5] != 5'b01000) begin
					step  <= 0;
					n     <= n - 1'd1;
					if (n == 0) state <= S_IDLE;
				end
			end
			3'd2: code_q <= obj_q;
			3'd3: col_q  <= obj_q[4:0];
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
	px1 <= ~colx[2:0];
	ox1 <= {2'd0, sx} + {5'd0, dot} - 10'd16;
	if (start) begin n <= 5'd31; step <= 0; state <= draw ? S_READ : S_IDLE; end
end
wire [2:0] ob_pen = {ob_2[px1], ob_1[px1], ob_0[px1]};
reg  [4:0] oc1;
always @(posedge clk) oc1 <= col_q;
wire       ob_we  = o1 & (ox1[9:8] == 0) & (ob_pen != 0);

// ---------------------------------------------------------------- line buffers
// The half being shown is cleared behind the beam (sprites only, the
// characters always fill the line).

wire [7:0] show_x = h[7:0] ^ {8{flip_now}};
wire       show   = v[0];
wire       wipe   = (div == 3'd4) & ~h[8];
wire [5:0] chr_b;
wire [7:0] obj0_b, obj1_b;
dpram #(9, 6) chr_buf
(
	.clk(clk),
	.a_addr({bank, x2}), .a_din({fg_pen, bg_pen}), .a_we(c2), .a_dout(),
	.b_addr({show, show_x}), .b_dout(chr_b)
);
dpram #(8, 8) obj_buf0
(
	.clk(clk),
	.a_addr(show ? ox1[7:0] : show_x), .a_din(show ? {oc1, ob_pen} : 8'd0), .a_we(show ? ob_we : wipe), .a_dout(),
	.b_addr(show_x), .b_dout(obj0_b)
);
dpram #(8, 8) obj_buf1
(
	.clk(clk),
	.a_addr(show ? show_x : ox1[7:0]), .a_din(show ? 8'd0 : {oc1, ob_pen}), .a_we(show ? wipe : ob_we), .a_dout(),
	.b_addr(show_x), .b_dout(obj1_b)
);

// ---------------------------------------------------------------- colours

wire [7:0] obj_b = show ? obj1_b : obj0_b;

// MAME shows colour set 25 in place of 1 in the background. Why is not known.
wire [4:0] bg_set = (bg_pal == 5'd1) ? 5'd25 : bg_pal;

// the usual four resistors: 2.2 kohm, 1 kohm, 470 ohm and 220 ohm
function [7:0] level(input [3:0] c);
	level = (c[0] ? 8'h0E : 8'd0) + (c[1] ? 8'h1F : 8'd0) + (c[2] ? 8'h43 : 8'd0) + (c[3] ? 8'h8F : 8'd0);
endfunction

always @(posedge clk) begin
	if (div == 3'd2) pal_a <= (chr_b[5:3] != 0) ? {fg_pal, chr_b[5:3]} :
	                          (obj_b[2:0] != 0) ? obj_b :
	                          (chr_b[2:0] != 0) ? {bg_set, chr_b[2:0]} : bg_color;
	if (div == 3'd5) rgb <= {level(red_q), level(grn_q), level(blu_q)};
end

endmodule
