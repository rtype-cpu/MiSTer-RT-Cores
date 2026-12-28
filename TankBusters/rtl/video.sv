//============================================================================
//  Tank Busters, picture
//
//  From back to front:
//    background  64 x 32 characters, scrolls both ways, 8 sets of 8 colours
//    sprites     64 of 32 x 32 dots, 16 colours
//    background  characters with bit 3 of their attribute (roofs, bridges)
//    text        64 x 32 characters, fixed, one colour each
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
	input             flip2,        // the board turns the picture for player 2
	input             osd_flip,     // turn all of it by 180 degrees
	input       [8:0] h,
	input       [8:0] v,
	input       [8:0] scroll_x,
	input       [7:0] scroll_y,

	// 16000 text (8 KB, 4 times the same)  18000 sprites (4 x 8 KB)
	// 20000 background (3 x 16 KB)  2C000 colours (4 x 32 bytes)
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	output     [10:0] bg_a,         // background: character and attribute
	input       [7:0] bg_q,
	input       [7:0] col_q,
	output     [10:0] txt_a,
	input       [7:0] txt_q,
	output reg  [7:0] obj_a,        // sprite list: flips and code, y, x bit 8, x
	input       [7:0] obj_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- ROMs

wire  [8:0] txt_ra;
wire [12:0] ob_ra;
wire [13:0] bg_ra;
wire  [7:0] txt_r, ob_3, ob_2, ob_1, ob_0, bg_2, bg_1, bg_0, pal_q;
reg   [6:0] pal_a;
dpram #(9)  rom_txt  (.clk(clk), .a_addr(rom_addr[8:0]),  .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:9]  == 9'h0B0)), .a_dout(), .b_addr(txt_ra), .b_dout(txt_r));
dpram #(13) rom_ob_3 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:13] == 5'h0C)),  .a_dout(), .b_addr(ob_ra), .b_dout(ob_3));
dpram #(13) rom_ob_2 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:13] == 5'h0D)),  .a_dout(), .b_addr(ob_ra), .b_dout(ob_2));
dpram #(13) rom_ob_1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:13] == 5'h0E)),  .a_dout(), .b_addr(ob_ra), .b_dout(ob_1));
dpram #(13) rom_ob_0 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:13] == 5'h0F)),  .a_dout(), .b_addr(ob_ra), .b_dout(ob_0));
dpram #(14) rom_bg_2 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:14] == 4'h8)),   .a_dout(), .b_addr(bg_ra), .b_dout(bg_2));
dpram #(14) rom_bg_1 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:14] == 4'h9)),   .a_dout(), .b_addr(bg_ra), .b_dout(bg_1));
dpram #(14) rom_bg_0 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:14] == 4'hA)),   .a_dout(), .b_addr(bg_ra), .b_dout(bg_0));
dpram #(7)  rom_pal  (.clk(clk), .a_addr(rom_addr[6:0]),  .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:14] == 4'hB)),   .a_dout(), .b_addr(pal_a), .b_dout(pal_q));

// ---------------------------------------------------------------- the line to draw
// The picture is lines 8-247 and dots 128-447 of the board's 256 x 512.

wire       start  = (h == 0) & (div == 0);
wire [8:0] v_next = (v == 9'd261) ? 9'd0 : v + 1'd1;
wire       draw   = (v_next < 9'd240);
wire       bank   = ~v[0];                         // half of the buffers being drawn
reg        turn = 0, two = 0;
reg  [7:0] line = 0;
wire [8:0] v_draw = (v >= 9'd260) ? v - 9'd260 : v + 9'd2;
always @(posedge clk) begin
	if (ce_pix && v == 9'd250) begin turn <= osd_flip; two <= flip2; end
	// ready when the drawing of line v+1 starts
	if (ce_pix && h == 9'd455) line <= turn ? 8'd247 - v_draw[7:0] : 8'd8 + v_draw[7:0];
end

// For player 2 the board counts backwards. The program moves its text by 8
// columns and one row then, the background by 67 dots and 9 lines, and gives
// the sprites other places: the numbers here make both players see the same.
wire [7:0] txt_y = two ? 8'd7 - line : line;       // 263 - line
wire [7:0] bg_y  = two ? 8'd8 - line + scroll_y : line + scroll_y;

// ---------------------------------------------------------------- characters
// One dot per clock: character code, picture ROM, buffer.

reg        c0 = 0, c1 = 0, c2 = 0;
reg  [8:0] x0, x1, x2;
wire [8:0] tx = two ? 9'd383 - x0 : 9'd128 + x0;
wire [8:0] bx = two ? 9'd380 - x0 + scroll_x : 9'd128 + x0 + scroll_x;
reg  [2:0] ts1, ts2, bs1, bs2;
reg  [1:0] tc2;
reg  [3:0] ba2;
assign txt_a  = {txt_y[7:3], tx[8:3]};
assign bg_a   = {bg_y[7:3],  bx[8:3]};
assign txt_ra = {txt_q[5:0], txt_y[2:0]};
assign bg_ra  = {col_q[2:0], bg_q, ~bg_y[2:0]};
always @(posedge clk) begin
	if (start) begin c0 <= draw; x0 <= 0; end
	else if (c0) begin
		x0 <= x0 + 1'd1;
		if (x0 == 9'd319) c0 <= 0;
	end
	c1 <= c0; x1 <= x0; bs1 <= bx[2:0]; ts1 <= tx[2:0];
	c2 <= c1; x2 <= x1; bs2 <= ~bs1;    ts2 <= ~ts1;
	tc2 <= {txt_q[6], txt_q[7]};
	ba2 <= {col_q[3], col_q[6], col_q[4], col_q[5]};
end
wire       txt_on = txt_r[ts2];
wire [2:0] bg_pen = ~{bg_2[bs2], bg_1[bs2], bg_0[bs2]};

// ---------------------------------------------------------------- sprites
// Drawn from the first to the last, so the last one ends on top.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2;
reg  [1:0] state = S_IDLE;
reg  [5:0] n;
reg  [2:0] step;
reg  [7:0] code_q;                                 // flip x, flip y, code
reg        x8;
reg  [9:0] sx;
reg  [4:0] row, dot;
always @(*) case (step)                            // y first
	3'd0:    obj_a = {n, 2'd1};
	3'd1:    obj_a = {n, 2'd0};
	3'd2:    obj_a = {n, 2'd2};
	default: obj_a = {n, 2'd3};
endcase
// the first line of a sprite is 226 - y, for player 2 233 - y
wire [9:0] sum  = {2'd0, line} + {2'd0, obj_q} - (two ? 10'd233 : 10'd226);
wire [4:0] col  = dot ^ {5{code_q[7]}};
wire [4:0] rowf = row ^ {5{code_q[6]}};
assign ob_ra = {code_q[5:0], rowf[4], col[4], rowf[3], col[3], ~rowf[2:0]};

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
				if (sum[9:5] != 0 || obj_q == 8'd4) begin      // 4: not shown
					step  <= 0;
					n     <= n + 1'd1;
					if (&n) state <= S_IDLE;
				end
			end
			3'd2: code_q <= obj_q;
			3'd3: x8 <= obj_q[0];
			3'd4: begin sx <= {1'b0, x8, obj_q} - 10'd135; dot <= 0; state <= S_DRAW; end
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
wire [3:0] ob_pen = {ob_3[px1], ob_2[px1], ob_1[px1], ob_0[px1]};
wire       ob_we  = o1 & (ox1 < 10'd320) & (ob_pen != 0);

// ---------------------------------------------------------------- line buffers
// The half being shown is cleared behind the beam (sprites only, the
// characters always fill the line).

wire [8:0] show_x = turn ? 9'd319 - h : h;
wire       show   = v[0];
wire       wipe   = (div == 3'd4) & (h < 9'd320);
wire [9:0] chr_b;
wire [3:0] obj0_b, obj1_b;
dpram #(10, 10) chr_buf
(
	.clk(clk),
	.a_addr({bank, x2}), .a_din({txt_on, tc2, ba2, bg_pen}), .a_we(c2), .a_dout(),
	.b_addr({show, show_x}), .b_dout(chr_b)
);
dpram #(9, 4) obj_buf0
(
	.clk(clk),
	.a_addr(show ? ox1[8:0] : show_x), .a_din(show ? ob_pen : 4'd0), .a_we(show ? ob_we : wipe), .a_dout(),
	.b_addr(show_x), .b_dout(obj0_b)
);
dpram #(9, 4) obj_buf1
(
	.clk(clk),
	.a_addr(show ? show_x : ox1[8:0]), .a_din(show ? 4'd0 : ob_pen), .a_we(show ? wipe : ob_we), .a_dout(),
	.b_addr(show_x), .b_dout(obj1_b)
);

// ---------------------------------------------------------------- colours
// Colour PROMs: 00 sprites, 20 and 40 background, 60 text. How their outputs
// are wired and with which resistors is not known, this follows MAME.

wire [3:0] obj_b = show ? obj1_b : obj0_b;

function [7:0] level3(input [2:0] c);
	case (c)
		3'd0: level3 = 8'h00;
		3'd1: level3 = 8'h21;
		3'd2: level3 = 8'h47;
		3'd3: level3 = 8'h68;
		3'd4: level3 = 8'h97;
		3'd5: level3 = 8'hB8;
		3'd6: level3 = 8'hDE;
		3'd7: level3 = 8'hFF;
	endcase
endfunction

always @(posedge clk) begin
	if (div == 3'd2) pal_a <= chr_b[9] ? {4'b1100, chr_b[8:7], 1'b1} :
	                          (obj_b != 0 && !chr_b[6]) ? {3'b000, obj_b} : {1'b0, chr_b[5:0]} + 7'h20;
	if (div == 3'd5) rgb <= {{4{pal_q[7:6]}}, level3(pal_q[5:3]), level3(pal_q[2:0])};
end

endmodule
