//============================================================================
//  Nuova Videotron Stunt Air, picture
//
//  Two layers of 32 x 32 characters and 64 sprites of 16 x 16 dots. From back
//  to front:
//    background, 4 colours per character, scrolls sideways
//    white text without bit 7, transparent
//    sprites
//    text with bit 7, white on black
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
	input             flip,         // turn the picture by 180 degrees (added)
	input       [7:0] scroll,
	input       [1:0] bank_obj,     // sprite pictures, bits 7 and 6 of the number
	input       [8:0] h,
	input       [8:0] v,
	input       [8:0] h_last,
	input       [8:0] v_last,

	// 0000 text (8 KB)  2000 background (2 x 8 KB)  6000 sprites (2 x 8 KB)
	// A000 colours: red, green and blue (2 x 256 x 4 bits)
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output      [9:0] fg_a,
	input       [7:0] fg_q,
	output      [9:0] bg_a,
	input       [7:0] bg_q,
	input       [7:0] at_q,
	output     [10:0] obj_a,        // 16 bytes each: 0 y, 1 number and flip, 4 colour, 5 x
	input       [7:0] obj_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- ROMs

wire [12:0] fg_ra, bg_ra, ob_ra;
wire  [7:0] fg_rq, bg_1, bg_0, ob_1, ob_0;
wire  [3:0] pal_l, pal_h;
reg   [4:0] pal_a;
wire  [4:0] part = rom_wr ? 5'd1 << rom_addr[15:13] : 5'd0;
wire        part_pal = rom_wr & (rom_addr[15:9] == 7'b1010000);
dpram #(13) rom_fg   (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(part[0]), .a_dout(), .b_addr(fg_ra), .b_dout(fg_rq));
dpram #(13) rom_bg_1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(part[1]), .a_dout(), .b_addr(bg_ra), .b_dout(bg_1));
dpram #(13) rom_bg_0 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(part[2]), .a_dout(), .b_addr(bg_ra), .b_dout(bg_0));
dpram #(13) rom_ob_1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(part[3]), .a_dout(), .b_addr(ob_ra), .b_dout(ob_1));
dpram #(13) rom_ob_0 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(part[4]), .a_dout(), .b_addr(ob_ra), .b_dout(ob_0));
dpram #(8, 4) rom_pal_l (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(part_pal & ~rom_addr[8]), .a_dout(), .b_addr({3'b111, pal_a}), .b_dout(pal_l));
dpram #(8, 4) rom_pal_h (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(part_pal &  rom_addr[8]), .a_dout(), .b_addr({3'b111, pal_a}), .b_dout(pal_h));

// ---------------------------------------------------------------- the line to draw
// The board counts the lines of the picture from 16 to 239.

wire       start  = (h == 0) & (div == 0);
wire [8:0] v_next = (v == v_last) ? 9'd0 : v + 1'd1;
wire       draw   = (v_next < 9'd224);
wire       bank   = ~v[0];                         // half of the buffers being drawn
reg        flip_now = 0;
reg  [7:0] line = 0;
wire [8:0] v_draw = (v_next == v_last) ? 9'd0 : v_next + 1'd1;
always @(posedge clk) begin
	if (ce_pix && v == 9'd240) flip_now <= flip;
	// ready when the drawing of line v+1 starts
	if (ce_pix && h == h_last) line <= flip_now ? 8'd239 - v_draw[7:0] : 8'd16 + v_draw[7:0];
end

// ---------------------------------------------------------------- characters
// One dot per clock: character, picture ROM, buffer.

reg        c0 = 0, c1 = 0, c2 = 0;
reg  [7:0] x0, x1, x2;
wire [7:0] bx = x0 + scroll;
reg  [2:0] bx1, bx2;
reg  [2:0] col2;
reg        op2;
assign fg_a  = {line[7:3], x0[7:3]};
assign bg_a  = {line[7:3], bx[7:3]};
assign fg_ra = {3'b000, fg_q[6:0], line[2:0]};
assign bg_ra = {1'b0, at_q[3], bg_q, line[2:0]};
always @(posedge clk) begin
	if (start) begin c0 <= draw; x0 <= 0; end
	else if (c0) begin
		x0 <= x0 + 1'd1;
		if (&x0) c0 <= 0;
	end
	c1 <= c0; x1 <= x0; bx1 <= ~bx[2:0];
	c2 <= c1; x2 <= x1; bx2 <= bx1; col2 <= at_q[2:0]; op2 <= fg_q[7];
end
wire [6:0] chr_d = {op2, fg_rq[~x2[2:0]], col2, bg_1[bx2], bg_0[bx2]};

// ---------------------------------------------------------------- sprites
// Drawn from the first to the last, so the last one ends on top.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2;
reg  [1:0] state = S_IDLE;
reg  [5:0] n;
reg  [2:0] step;
reg  [7:0] num;
reg  [2:0] ocol;
reg  [7:0] sx;
reg  [3:0] row, dot;
assign obj_a = {1'b0, n, 1'b0, step[1], 1'b0, step[0] ^ step[1]};     // 0, 1, 5, 4
wire [7:0] sum = line + obj_q + 8'd16;
assign ob_ra = {bank_obj, num[5:0], row[3] ^ num[7], dot[3], row[2:0] ^ {3{num[7]}}};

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
				if (sum[7:4] != 0) begin
					step <= 0;
					n    <= n + 1'd1;
					if (&n) state <= S_IDLE;
				end
			end
			3'd2: num <= obj_q;
			3'd3: sx  <= obj_q;
			3'd4: begin ocol <= obj_q[2:0]; dot <= 0; state <= S_DRAW; end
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
	px1 <= ~dot[2:0];
	ox1 <= {1'b0, sx} + {5'd0, dot};
	if (start) begin n <= 0; step <= 0; state <= draw ? S_READ : S_IDLE; end
end
reg  [2:0] ocol1;                                  // the next sprite may be read already
always @(posedge clk) ocol1 <= ocol;
wire [1:0] ob_pen = {ob_1[px1], ob_0[px1]};
wire       ob_we  = o1 & ~ox1[8] & (ob_pen != 0);

// ---------------------------------------------------------------- line buffers
// The half being shown is cleared behind the beam (sprites only, the
// characters always fill the line). A turned picture is read from the end.

wire       show = v[0];
wire [7:0] hs   = h[7:0] ^ {8{flip_now}};
wire       wipe = (div == 3'd4) & ~h[8];
wire [6:0] chr_b;
wire [4:0] obj0_b, obj1_b;
dpram #(9, 7) chr_buf
(
	.clk(clk),
	.a_addr({bank, x2}), .a_din(chr_d), .a_we(c2), .a_dout(),
	.b_addr({show, hs}), .b_dout(chr_b)
);
dpram #(8, 5) obj_buf0
(
	.clk(clk),
	.a_addr(show ? ox1[7:0] : hs), .a_din(show ? {ocol1, ob_pen} : 5'd0), .a_we(show ? ob_we : wipe), .a_dout(),
	.b_addr(hs), .b_dout(obj0_b)
);
dpram #(8, 5) obj_buf1
(
	.clk(clk),
	.a_addr(show ? hs : ox1[7:0]), .a_din(show ? 5'd0 : {ocol1, ob_pen}), .a_we(show ? wipe : ob_we), .a_dout(),
	.b_addr(hs), .b_dout(obj1_b)
);

// ---------------------------------------------------------------- colours
// The resistors of the board are not known: even steps, as in MAME.

wire [4:0] obj_b  = show ? obj1_b : obj0_b;
wire       is_obj = (obj_b[1:0] != 0);
wire [7:0] pal    = {pal_h, pal_l};
reg        txt, white;
always @(posedge clk) begin
	if (div == 3'd2) begin
		pal_a <= is_obj ? obj_b : chr_b[4:0];
		txt   <= chr_b[6] | (chr_b[5] & ~is_obj);
		white <= chr_b[5];
	end
	if (div == 3'd5) rgb <= txt ? {24{white}} :
		{pal[2:0], pal[2:0], pal[2:1], pal[5:3], pal[5:3], pal[5:4], {4{pal[7:6]}}};
end

endmodule
