//============================================================================
//  D-Day, picture
//
//  From back to front: characters with bit 7 of their colour byte set (the
//  far scenery), 256 sprites of 16 x 16 dots, the other background
//  characters, the text. The first and the last two columns of the text are
//  never see-through. On the turned monitor they are the top and the bottom.
//
//  Characters are read dot by dot. Sprites are drawn into a line buffer while
//  the line before is shown.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,          // 0 is the first clock of a dot
	input             flip,         // added: turns the finished picture
	input             flip_latch,   // the board's own signal
	input       [8:0] h,
	input       [8:0] v,
	input       [7:0] scroll,
	input             char_bank,

	// 00000 sprites (32 KB)  08000 text (8 KB)  0A000 background (8 KB)  0C000 PROMs
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output      [9:0] text_a,
	input       [7:0] text_q,
	output     [10:0] back_a,
	input       [7:0] back_q,
	output     [ 9:0] obj_a,
	input       [7:0] obj_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- ROMs

reg  [13:0] spr_a;
reg  [11:0] chr_a, bg_a;
wire  [7:0] spr_hi, spr_lo, chr_hi, chr_lo, bg_hi, bg_lo;
wire        wr_chr = rom_wr & (rom_addr[15:13] == 3'd4);
wire        wr_bg  = rom_wr & (rom_addr[15:13] == 3'd5);
dpram #(14) rom_16_17 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:14] == 2'd0)), .a_dout(), .b_addr(spr_a), .b_dout(spr_hi));
dpram #(14) rom_18_19 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:14] == 2'd1)), .a_dout(), .b_addr(spr_a), .b_dout(spr_lo));
dpram #(12) rom_14 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(wr_chr & ~rom_addr[12]), .a_dout(), .b_addr(chr_a), .b_dout(chr_lo));
dpram #(12) rom_15 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(wr_chr &  rom_addr[12]), .a_dout(), .b_addr(chr_a), .b_dout(chr_hi));
dpram #(12) rom_12 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(wr_bg  & ~rom_addr[12]), .a_dout(), .b_addr(bg_a),  .b_dout(bg_lo));
dpram #(12) rom_13 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(wr_bg  &  rom_addr[12]), .a_dout(), .b_addr(bg_a),  .b_dout(bg_hi));

// PROMs: 4l + 5p low half of the colours, 4m + 5n high half, 3l colour of each text cell
reg   [8:0] pen;
wire  [7:0] pal_lo, pal_hi, cell_q;
wire  [7:0] cell_a;
wire        wr_prom = rom_wr & (rom_addr[15:12] == 4'hC);
dpram #(9) prom_lo   (.clk(clk), .a_addr(rom_addr[8:0]), .a_din(rom_data), .a_we(wr_prom & (rom_addr[11:9] == 3'd0)), .a_dout(), .b_addr(pen), .b_dout(pal_lo));
dpram #(9) prom_hi   (.clk(clk), .a_addr(rom_addr[8:0]), .a_din(rom_data), .a_we(wr_prom & (rom_addr[11:9] == 3'd1)), .a_dout(), .b_addr(pen), .b_dout(pal_hi));
dpram #(8) prom_cell (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(wr_prom & (rom_addr[11:8] == 4'd4)), .a_dout(), .b_addr(cell_a), .b_dout(cell_q));

// ---------------------------------------------------------------- characters
// The dot after the one being shown, on the board's own 256 x 256 picture.

wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
wire       wrap   = (h == 9'd383);
wire [8:0] dot_h  = wrap ? 9'd0 : h + 1'd1;
wire [8:0] dot_v  = wrap ? v_next : v;
wire [7:0] line   = dot_v[7:0] + 8'd16;
wire [7:0] px     = dot_h[7:0] ^ {8{flip}};
wire [7:0] py     = line ^ {8{flip}};
wire [7:0] tx     = px ^ {8{flip_latch}};
wire [7:0] ty     = py ^ {8{flip_latch}};
wire [7:0] bx     = tx + scroll;

assign text_a = {ty[7:3], tx[7:3]};
assign cell_a = {ty[7:5], tx[7:3]};
assign back_a = {div >= 3'd3, ty[7:3], bx[7:3]};

reg  [7:0] code_t, code_b, attr;
always @(*) begin
	chr_a = {char_bank, code_t, ty[2:0]};
	bg_a  = {attr[3], code_b, ty[2:0]};
end

wire [2:0] ts = ~tx[2:0], bs = ~bx[2:0];
wire [1:0] pen_t = {chr_hi[ts], chr_lo[ts]};
wire [1:0] pen_b = {bg_hi[bs], bg_lo[bs]};
wire       solid = (tx[7:4] == 4'h0) | (tx[7:4] == 4'hF);
wire       over  = ~attr[7] & (pen_b != 0);
wire [5:0] obj_dot;

always @(posedge clk) begin
	if (div == 3'd2) begin code_t <= text_q; code_b <= back_q; end
	if (div == 3'd4) attr <= back_q;
	if (div == 3'd7)
		if (solid || pen_t != 0)    pen <= {3'b000, cell_q[3:0], pen_t};
		else if (over)              pen <= {3'b100, attr[6], attr[2:0], pen_b};
		else if (obj_dot[1:0] != 0) pen <= {3'b000, obj_dot};
		else if (attr[7])           pen <= {3'b100, attr[6], attr[2:0], pen_b};
		else                        pen <= 9'h100;
	if (div == 3'd2) rgb <= {weight(pal_lo[2:0]), weight({pal_hi[1:0], pal_lo[3]}), weight({pal_hi[3:2], 1'b0})};
end

function [7:0] weight(input [2:0] c);
	weight = (c[0] ? 8'h21 : 8'h00) + (c[1] ? 8'h47 : 8'h00) + (c[2] ? 8'h97 : 8'h00);
endfunction

// ---------------------------------------------------------------- sprites
// 0 place across the screen  1 mirror, code  2 mirror, code, colour  3 place along the line
// All are drawn in turn, a later one covers an earlier one.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2;
reg  [1:0] state = S_IDLE;
reg  [7:0] n;
reg  [2:0] step;
reg  [3:0] dot;
reg  [7:0] code, flags, left;
reg  [3:0] row;
wire [7:0] draw_y = (v_next[7:0] + 8'd16) ^ {8{flip}};
wire [7:0] top    = 8'd248 - obj_q;
wire [8:0] down   = {1'b0, draw_y} - {1'b0, top};

assign obj_a = {n, step[1:0]};

// The program turns the sprites' other direction itself.
wire       mirror_x = flags[7] ^ flip_latch;
wire [3:0] sx = dot ^ {4{mirror_x}};
wire [3:0] sy = row ^ {4{code[7]}};
always @(*) spr_a = {~sx[3], flags[5:4], code[6:0], sy};

reg        go;
reg  [2:0] bit_1;
reg  [8:0] x_1;
always @(posedge clk) begin
	go <= 0;
	case (state)
	S_READ: begin
		step <= step + 1'd1;
		case (step)
			3'd1: begin
				row <= down[3:0];
				if (down[8:4] != 0) begin
					step <= 0;
					n    <= n + 1'd1;
					if (&n) state <= S_IDLE;
				end
			end
			3'd2: code  <= obj_q;
			3'd3: flags <= obj_q;
			3'd4: begin
				left  <= flip_latch ? 8'd248 - obj_q : obj_q - 8'd8;
				dot   <= 0;
				state <= S_DRAW;
			end
			default: ;
		endcase
	end
	S_DRAW: begin
		go  <= 1;
		dot <= dot + 1'd1;
		if (&dot) begin
			step  <= 0;
			n     <= n + 1'd1;
			state <= (&n) ? S_IDLE : S_READ;
		end
	end
	default: ;
	endcase
	bit_1 <= ~sx[2:0];
	x_1   <= {1'b0, left} + dot;
	if (h == 0 && div == 0) begin state <= S_READ; n <= 0; step <= 0; go <= 0; end
end

reg  [3:0] colour_1;
always @(posedge clk) colour_1 <= flags[3:0];
wire [1:0] pen_o  = {spr_hi[bit_1], spr_lo[bit_1]};
wire       obj_we = go & (pen_o != 0) & ~x_1[8];

// one half is drawn while the other is shown and wiped
wire       show = dot_v[0];
wire       wipe = (div == 3'd7) & ~dot_h[8];
wire [5:0] buf0_q, buf1_q;
dpram #(8, 6) buf0
(
	.clk(clk),
	.a_addr(show ? x_1[7:0] : px), .a_din(show ? {colour_1, pen_o} : 6'd0), .a_we(show ? obj_we : wipe), .a_dout(),
	.b_addr(px), .b_dout(buf0_q)
);
dpram #(8, 6) buf1
(
	.clk(clk),
	.a_addr(show ? px : x_1[7:0]), .a_din(show ? 6'd0 : {colour_1, pen_o}), .a_we(show ? wipe : obj_we), .a_dout(),
	.b_addr(px), .b_dout(buf1_q)
);
assign obj_dot = show ? buf1_q : buf0_q;

endmodule
