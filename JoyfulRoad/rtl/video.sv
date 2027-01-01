//============================================================================
//  Joyful Road / Munch Mobile, picture
//
//  From back to front: a background of 16 x 16 blocks of 32 x 32 dots that
//  scrolls along the line, sprites of 16 x 32 wide dots, and two columns of
//  8 x 8 characters at each end of the line for the score. On the turned
//  monitor these are the top and the bottom. Background and sprites have
//  dots of double width.
//
//  The background and the characters are read dot by dot. The sprites are
//  drawn into a line buffer while the line before is shown.
//
//  The board scans the picture from MAME's last dot of its last line to the
//  first dot of its first, unless the program sets INV. The names px and
//  the characters' and scenery's lines below are the numbers MAME uses.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The board scans from the other end of the picture while INV is off, from the schematics in
// the Centuri manual; this differs from MAME.
module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,          // 0 is the first clock of a dot
	input             last_dot,
	input             last_line,
	input             flip,         // added: turns the finished picture
	input             inv,          // the board's own signal
	input       [8:0] h,
	input       [8:0] v,
	input       [1:0] back_bank,    // colours
	input       [1:0] obj_bank,
	input       [7:0] first,        // sprite drawn first, 7 half of the scenery
	input       [7:0] down,         // scroll across the lines
	input       [7:0] scroll,
	input       [7:0] mode,         // 7 lowest scroll bit, 6 one-colour sprites

	// 0000 characters (8 KB)  2000 block layout (4 KB)  3000 background (4 KB)
	// 4000 sprites (24 KB)    A000 one-colour sprites (8 KB)  C000 colours
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output      [6:0] text_a,
	input       [7:0] text_q,
	output      [7:0] back_a,
	input       [7:0] back_q,
	output      [9:0] obj_a,
	input       [7:0] obj_x_q,
	input       [7:0] obj_tile_q,
	input       [7:0] obj_attr_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- ROMs

wire        wr = rom_wr;
wire [11:0] ra = rom_addr[11:0];
wire [12:0] rs = rom_addr[12:0];
reg  [11:0] chr_a, lay_a, bg_a, spr_a;
wire  [7:0] chr1_q, chr2_q, lay_q, bg_q;
wire  [7:0] f1_q, f2_q, f3_q, fh_q, pal_q;
reg         spr_half;
reg   [7:0] pen;
dpram #(12) rom_s1 (.clk(clk), .a_addr(ra), .a_din(rom_data), .a_we(wr & (rom_addr[15:12] == 4'h0)), .a_dout(), .b_addr(chr_a), .b_dout(chr1_q));
dpram #(12) rom_s2 (.clk(clk), .a_addr(ra), .a_din(rom_data), .a_we(wr & (rom_addr[15:12] == 4'h1)), .a_dout(), .b_addr(chr_a), .b_dout(chr2_q));
dpram #(12) rom_b1 (.clk(clk), .a_addr(ra), .a_din(rom_data), .a_we(wr & (rom_addr[15:12] == 4'h2)), .a_dout(), .b_addr(lay_a), .b_dout(lay_q));
dpram #(12) rom_b2 (.clk(clk), .a_addr(ra), .a_din(rom_data), .a_we(wr & (rom_addr[15:12] == 4'h3)), .a_dout(), .b_addr(bg_a),  .b_dout(bg_q));
dpram #(13) rom_f1 (.clk(clk), .a_addr(rs), .a_din(rom_data), .a_we(wr & (rom_addr[15:13] == 3'd2)), .a_dout(), .b_addr({spr_half, spr_a}), .b_dout(f1_q));
dpram #(13) rom_f2 (.clk(clk), .a_addr(rs), .a_din(rom_data), .a_we(wr & (rom_addr[15:13] == 3'd3)), .a_dout(), .b_addr({spr_half, spr_a}), .b_dout(f2_q));
dpram #(13) rom_f3 (.clk(clk), .a_addr(rs), .a_din(rom_data), .a_we(wr & (rom_addr[15:13] == 3'd4)), .a_dout(), .b_addr({spr_half, spr_a}), .b_dout(f3_q));
dpram #(13) rom_h  (.clk(clk), .a_addr(rs), .a_din(rom_data), .a_we(wr & (rom_addr[15:13] == 3'd5)), .a_dout(), .b_addr({spr_half, spr_a}), .b_dout(fh_q));
dpram #(8)  prom   (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(wr & (rom_addr[15:12] == 4'hC)), .a_dout(), .b_addr(pen), .b_dout(pal_q));

// ---------------------------------------------------------------- the dot after the one being shown

wire [8:0] v_next = last_line ? 9'd0 : v + 1'd1;
wire [8:0] dot_h  = last_dot ? 9'd0 : h + 1'd1;
wire [8:0] dot_v  = last_dot ? v_next : v;
wire [8:0] dot_f  = flip ? 9'd319 - dot_h : dot_h;
wire [7:0] line_f = (flip ? 8'd239 - dot_v[7:0] : dot_v[7:0]) + 8'd16;     // VA-VH
wire [8:0] px     = inv ? dot_f : 9'd319 - dot_f;
wire [7:0] ty     = inv ? line_f : ~line_f;
wire [8:0] by     = scenery(line_f);

// The line of the background and the sprites: E11/E12, D11/D12 and D9/D10
function [8:0] scenery(input [7:0] n);
	reg [8:0] sum, x, y;
	begin
		sum     = {1'b0, n} + {1'b0, down};
		x       = {sum[8] ^ first[7], sum[7:0]} ^ {9{~inv}};
		y       = {1'b0, x[7:0]} + (inv ? 9'h0EF : 9'h011);
		scenery = {x[8] ^ inv ^ y[8], y[7:0]};
	end
endfunction

// Characters: four rows of 32 at the two ends of the line
wire       solid  = (px < 9'd16) | (px >= 9'd304);
assign     text_a = {px[8], ~px[3], ty[7:3]};

// Background: b is the place in the 512 dots of the whole scenery
wire [8:0] b      = px + {scroll, mode[7]} + 9'd208;
assign     back_a = {b[8:5], by[8:5]};

reg  [7:0] code;
reg  [7:0] chr1, chr2;
always @(*) begin
	chr_a = {text_q, ty[2:0], div >= 3'd4};
	lay_a = {by[4:3], back_q, b[4:3]};
	bg_a  = {lay_q, by[2:0], div < 3'd5};       // the ROM's halves are swapped
end

reg  [7:0] bg_l;
wire [2:0] bit_t = px[2:0];
wire [1:0] bit_b = ~b[2:1];
wire [3:0] pen_t = {chr1[bit_t], chr1_q[bit_t], chr2[bit_t], chr2_q[bit_t]};
wire [3:0] pen_b = {bg_l[{1'b1, bit_b}], bg_l[{1'b0, bit_b}], bg_q[{1'b1, bit_b}], bg_q[{1'b0, bit_b}]};
wire [5:0] obj_dot;

always @(posedge clk) begin
	if (div == 3'd4) begin chr1 <= chr1_q; chr2 <= chr2_q; end
	if (div == 3'd5) bg_l <= bg_q;
	if (div == 3'd7)
		if (solid)           pen <= {2'b00, back_bank, pen_t};
		else if (obj_dot[5]) pen <= {1'b1, obj_bank, obj_dot[4:0]};
		else                 pen <= {2'b01, back_bank, pen_b};
	if (div == 3'd2) rgb <= {weight(pal_q[2:0]), weight(pal_q[5:3]),
	                         (pal_q[6] ? 8'h52 : 8'h00) + (pal_q[7] ? 8'hAD : 8'h00)};
end

function [7:0] weight(input [2:0] c);
	weight = (c[0] ? 8'h21 : 8'h00) + (c[1] ? 8'h47 : 8'h00) + (c[2] ? 8'h97 : 8'h00);
endfunction

// ---------------------------------------------------------------- sprites
// 8 strips of 32 lines with 64 sprites each. Only this line's strip and the
// one before can reach the line. The order is from the first sprite on, for
// each number the strip before and then this one. Later ones cover earlier.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2;
reg  [1:0] state = S_IDLE;
reg  [6:0] n;                       // number, strip
reg  [2:0] step;
reg  [3:0] dot;
reg  [7:0] left;
wire [7:0] line_n = (flip ? 8'd239 - v_next[7:0] : v_next[7:0]) + 8'd16;
wire [8:0] draw_y = scenery(line_n);
wire [3:0] strip  = draw_y[8:5] - {3'b000, ~n[0]};
wire [5:0] number = n[6:1] + first[5:0];
assign     obj_a  = {strip, number};
wire [8:0] below  = draw_y - {strip, obj_attr_q[6:2]};   // lines below the sprite's top
wire       hit    = obj_attr_q[7] & (below[8:5] == 4'd0);

reg        go;
reg  [2:0] bit_1;
reg  [7:0] x_1;
reg  [1:0] colour;
always @(posedge clk) begin
	go <= 0;
	case (state)
	S_READ: begin
		step <= step + 1'd1;
		if (step == 3'd1) begin
			step   <= 0;
			dot    <= 0;
			colour <= ~obj_attr_q[1:0];
			left   <= 8'hE0 - scroll - {obj_tile_q[7], obj_x_q[7:1]};
			spr_a  <= {~obj_tile_q[6:0], below[4:0]};
			if (hit) state <= S_DRAW;
			else begin
				n <= n + 1'd1;
				if (&n) state <= S_IDLE;
			end
		end
	end
	S_DRAW: begin
		go  <= 1;
		dot <= dot + 1'd1;
		if (&dot) begin
			n     <= n + 1'd1;
			state <= (&n) ? S_IDLE : S_READ;
		end
	end
	default: ;
	endcase
	bit_1 <= dot[2:0];
	x_1   <= left + dot;
	if (h == 0 && div == 0) begin state <= S_READ; n <= 0; step <= 0; go <= 0; end
end
always @(*) spr_half = dot[3];

// The colour belongs to the dot that comes out of the ROM one clock later.
reg  [1:0] colour_1;
always @(posedge clk) colour_1 <= colour;
wire [2:0] pen_o  = mode[6] ? {3{fh_q[bit_1]}} : {f3_q[bit_1], f2_q[bit_1], f1_q[bit_1]};
wire       obj_we = go & (pen_o != 3'd7);

// one half is drawn while the other is shown and wiped
wire       show   = dot_v[0];
wire [8:0] shown  = px + 9'd144 + mode[7];
wire       backwards = flip ~^ inv;
wire       wipe   = (div == 3'd7) & (shown[0] ^ backwards | (dot_h == 9'd319)) & (dot_h < 9'd320);
wire [5:0] buf0_q, buf1_q;
dpram #(8, 6) buf0
(
	.clk(clk),
	.a_addr(show ? x_1 : shown[8:1]), .a_din(show ? {1'b1, colour_1, pen_o} : 6'd0), .a_we(show ? obj_we : wipe), .a_dout(),
	.b_addr(shown[8:1]), .b_dout(buf0_q)
);
dpram #(8, 6) buf1
(
	.clk(clk),
	.a_addr(show ? shown[8:1] : x_1), .a_din(show ? 6'd0 : {1'b1, colour_1, pen_o}), .a_we(show ? wipe : obj_we), .a_dout(),
	.b_addr(shown[8:1]), .b_dout(buf1_q)
);
assign obj_dot = show ? buf1_q : buf0_q;

endmodule
