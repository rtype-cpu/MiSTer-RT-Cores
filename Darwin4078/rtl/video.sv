//============================================================================
//  Darwin 4078 picture
//
//  Background: 32 x 16 tiles of 16 x 16, scrolls along the long side.
//  Text:       32 x 32 tiles of 8 x 8, always in front.
//  Sprites:    64 of 16 x 16 or 16 x 32, in front of the background or behind
//              its solid pixels. Of two sprites the later one in the memory is
//              in front, whatever its priority bit says.
//  All with 7 colours and one transparent. Two PROMs give 256 colours of 12 bits.
//
//  The tiles are looked up again for every pixel (8 clocks). The sprites of a
//  line are drawn into a line memory during the line before.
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
	input       [8:0] scroll,
	input       [2:0] bg_color,

	// processor
	input       [9:0] a,
	input       [7:0] din,
	input             spr_we,
	input             fg_we,
	input             bg_we,
	output      [7:0] spr_q,
	output      [7:0] fg_q,
	output      [7:0] bg_q,

	// 24000 text (2000)  26000 background (18000)  3E000 sprites (18000)  56000 colours (200)
	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	output reg [11:0] rgb            // two ce_pix after x and y. Blue, green, red
);

////////////////////   MEMORY OF THE PROCESSOR   ////////////////////

reg [1:0] a0;
always @(posedge clk) a0 <= a[1:0];

wire [7:0] spr_qq[0:3], spr_b[0:3], bg_q0, bg_q1, bg_t0, bg_t1, fg_t;
wire [5:0] spr_i;
wire [8:0] bg_i;
wire [9:0] fg_i;
assign spr_q = spr_qq[a0];
assign bg_q  = a0[0] ? bg_q1 : bg_q0;

dpram #(6) spr_ram0 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd0), .a_dout(spr_qq[0]), .b_addr(spr_i), .b_dout(spr_b[0]));
dpram #(6) spr_ram1 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd1), .a_dout(spr_qq[1]), .b_addr(spr_i), .b_dout(spr_b[1]));
dpram #(6) spr_ram2 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd2), .a_dout(spr_qq[2]), .b_addr(spr_i), .b_dout(spr_b[2]));
dpram #(6) spr_ram3 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd3), .a_dout(spr_qq[3]), .b_addr(spr_i), .b_dout(spr_b[3]));
dpram #(9)  bg_ram0 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(bg_we & ~a[0]), .a_dout(bg_q0), .b_addr(bg_i), .b_dout(bg_t0));
dpram #(9)  bg_ram1 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(bg_we &  a[0]), .a_dout(bg_q1), .b_addr(bg_i), .b_dout(bg_t1));
dpram #(10) fg_ram  (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(fg_we),         .a_dout(fg_q),  .b_addr(fg_i), .b_dout(fg_t));

////////////////////   TILES   ////////////////////

reg [7:0] px, py;
reg [8:0] bx;
reg       shows = 0;                 // px is in the picture
always @(posedge clk) if (ce_pix) begin
	shows <= ~hblank;
	px <= x ^ {8{flip}};
	py <= y[7:0] ^ {8{flip}};
	bx <= {1'b0, x ^ {8{flip}}} + scroll;
end

assign bg_i = {bx[8:4], py[7:4]};
assign fg_i = {py[7:3], px[7:3]};

// Two planes in one ROM, the left four pixels of a byte's eight are four bits
// of each. The third plane shares its bytes with the tile 80 further on.
wire [18:0] bg_w = rom_addr - 19'h26000;
wire  [7:0] bg_d, bg_e, fg_d, fg_e;
rom #(16) bg_rom (.clk(clk), .we(rom_wr && bg_w < 19'h10000), .waddr(bg_w[15:0]), .din(rom_data),
	.addr({bg_t1[1:0], bx[2], bg_t0[7:0], bx[3], py[3:0]}), .dout(bg_d));
rom #(15) bg_rom3 (.clk(clk), .we(rom_wr && bg_w[18:15] == 4'd2), .waddr(bg_w[14:0]), .din(rom_data),
	.addr({bg_t1[1:0], bx[2], bg_t0[6:0], bx[3], py[3:0]}), .dout(bg_e));

wire [18:0] fg_w = rom_addr - 19'h24000;
rom #(12) fg_rom (.clk(clk), .we(rom_wr && fg_w[18:12] == 7'd0), .waddr(fg_w[11:0]), .din(rom_data),
	.addr({~px[2], fg_t, py[2:0]}), .dout(fg_d));
rom #(12) fg_rom3 (.clk(clk), .we(rom_wr && fg_w[18:12] == 7'd1), .waddr(fg_w[11:0]), .din(rom_data),
	.addr({~px[2], fg_t, py[2:0]}), .dout(fg_e));

wire [2:0] bg_p = {bg_e[{bg_t0[7], ~bx[1:0]}], bg_d[{1'b1, ~bx[1:0]}], bg_d[{1'b0, ~bx[1:0]}]};
wire [2:0] fg_p = {fg_e[{1'b0, ~px[1:0]}],     fg_d[{1'b1, ~px[1:0]}], fg_d[{1'b0, ~px[1:0]}]};

////////////////////   SPRITES   ////////////////////

// byte 0: CCCDPNNE  colour, double height, in front, number, on. 1: number. 2, 3: position
reg        side = 0;                 // the line memory that is shown
reg  [6:0] n = 7'd64;
reg  [2:0] state = 0;
reg  [7:0] ly;
reg  [9:0] code;
reg  [3:0] row;
reg  [2:0] col;
reg        front;
reg  [7:0] sx;
reg  [3:0] k;
wire [7:0] s = ly + spr_b[2];
wire       tall = spr_b[0][4];
wire       hit  = spr_b[0][0] && (&s[7:5]) && (tall | s[4]);
assign     spr_i = n[5:0];

wire [18:0] spr_w = rom_addr - 19'h3E000;
wire  [7:0] spr_d[0:2];
wire [14:0] spr_a = {code, ~k[3], row};
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : spr_roms
	rom #(15) spr_rom (.clk(clk), .we(rom_wr && spr_w[18:15] == g), .waddr(spr_w[14:0]), .din(rom_data), .addr(spr_a), .dout(spr_d[g]));
end endgenerate

// second step: the ROMs answer one clock after k
reg        draw = 0;
reg  [7:0] draw_x;
reg  [2:0] draw_b;
wire [2:0] draw_p = {spr_d[2][draw_b], spr_d[1][draw_b], spr_d[0][draw_b]};

always @(posedge clk) begin
	draw <= 0;
	case (state)
		0: if (~n[6]) state <= 1;                      // the memory reads
		1: begin
			code <= {spr_b[0][2:1], spr_b[1][7:1], tall ? s[4] : spr_b[1][0]};
			row  <= s[3:0]; col <= spr_b[0][7:5]; front <= spr_b[0][3];
			sx   <= 8'd240 - spr_b[3];
			k    <= 0;
			if (hit) state <= 2; else begin n <= n + 1'd1; state <= 0; end
		end
		default: begin
			draw <= 1; draw_x <= sx + k; draw_b <= ~k[2:0];
			k <= k + 1'd1;
			if (&k) begin n <= n + 1'd1; state <= 0; end
		end
	endcase
	if (line_end) begin
		side <= ~side; n <= 0; state <= 0; draw <= 0;
		ly <= (y[7:0] + 8'd2) ^ {8{flip}};             // y is about to become y + 1, draw the line after that
	end
end

// the line that was shown is emptied pixel by pixel
wire       put = draw && (draw_p != 0);
wire [6:0] line_q[0:1];
generate for (g = 0; g < 2; g = g + 1) begin : lines
	wire shown = (side == g);
	rom #(8, 7) line_ram (.clk(clk), .we(shown ? ce_pix & shows : put), .waddr(shown ? px : draw_x),
		.din(shown ? 7'd0 : {front, col, draw_p}), .addr(px), .dout(line_q[g]));
end endgenerate
wire [6:0] sp = line_q[side];

////////////////////   COLOUR   ////////////////////

reg  [7:0] color;
always @(posedge clk)
	color <= (fg_p != 0) ? {5'd0, fg_p} : (sp[2:0] != 0 && (sp[6] || bg_p == 0)) ? {2'b01, sp[5:0]} : {1'b1, bg_color, bg_t1[2], bg_p};

wire [18:0] pal_w = rom_addr - 19'h56000;
wire  [7:0] pal_rg;
wire  [3:0] pal_b;
rom #(8)    prom_rg (.clk(clk), .we(rom_wr && pal_w[18:8] == 11'd0), .waddr(pal_w[7:0]), .din(rom_data),      .addr(color), .dout(pal_rg));
rom #(8, 4) prom_b  (.clk(clk), .we(rom_wr && pal_w[18:8] == 11'd1), .waddr(pal_w[7:0]), .din(rom_data[3:0]), .addr(color), .dout(pal_b));

always @(posedge clk) if (ce_pix) rgb <= {pal_b, pal_rg};

endmodule
