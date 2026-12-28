//============================================================================
//  The Deep, picture: background, sprites, text in front, colours from PROMs
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,          // 48 MHz
	input             reset,
	input             ce_pix,
	input       [2:0] div,          // 7 with ce_pix
	input       [8:0] h,
	input       [8:0] v,
	input             flip,
	input             odd_frame,

	input             reg_wr,       // E200-E21F
	input       [4:0] reg_a,
	input       [7:0] reg_d,

	output     [11:0] bg_a,
	input       [7:0] bg_q,
	output      [8:0] obj_a,
	input      [15:0] obj_q,
	output     [10:0] text_a,
	input       [7:0] text_q,

	output     [15:0] bgrom_a,
	output            bgrom_rd,
	input             bgrom_ok,
	input      [31:0] bgrom_q,
	output     [15:0] objrom_a,
	output            objrom_rd,
	input             objrom_ok,
	input      [31:0] objrom_q,

	input             text_wr,
	input             prom_wr,
	input      [13:0] dl_a,
	input       [7:0] dl_d,

	output     [23:0] rgb           // steady at ce_pix, for the pixel h, v
);

// each line is drawn while the one above it is shown
reg        start = 0, side = 0;
reg  [7:0] line = 0;
always @(posedge clk) begin
	start <= 0;
	if (ce_pix && h == 9'd383) begin
		side  <= ~side;
		start <= (v >= 9'd6) && (v < 9'd247);
		line  <= v[7:0] + 8'd2;     // v goes up with this clock
	end
end

wire       bg_we, obj_we;
wire [7:0] bg_x, bg_d, obj_x, obj_d;
bac06 bac06
(
	.clk(clk), .reset(reset), .start(start), .line(line), .flip(flip),
	.reg_wr(reg_wr), .reg_a(reg_a), .reg_d(reg_d),
	.ram_a(bg_a), .ram_q(bg_q), .rom_a(bgrom_a), .rom_rd(bgrom_rd), .rom_ok(bgrom_ok), .rom_q(bgrom_q),
	.buf_we(bg_we), .buf_x(bg_x), .buf_d(bg_d)
);
mxc06 mxc06
(
	.clk(clk), .reset(reset), .start(start), .line(line), .flip(flip), .odd_frame(odd_frame),
	.ram_a(obj_a), .ram_q(obj_q), .rom_a(objrom_a), .rom_rd(objrom_rd), .rom_ok(objrom_ok), .rom_q(objrom_q),
	.buf_we(obj_we), .buf_x(obj_x), .buf_d(obj_d)
);

// line buffers: side is the one that is drawn. The sprites' is emptied behind the beam.
wire [7:0] bg_dot;
sdpram #(9) bg_buf (.clk(clk), .we(bg_we), .wa({side, bg_x}), .wd(bg_d), .ra({~side, h[7:0]}), .rd(bg_dot));

wire       wipe = ce_pix & ~h[8];
wire [7:0] obj_dot0, obj_dot1;
sdpram #(8) obj_buf0 (.clk(clk), .we(side ? wipe : obj_we), .wa(side ? h[7:0] : obj_x), .wd(side ? 8'd0 : obj_d), .ra(h[7:0]), .rd(obj_dot0));
sdpram #(8) obj_buf1 (.clk(clk), .we(side ? obj_we : wipe), .wa(side ? obj_x : h[7:0]), .wd(side ? obj_d : 8'd0), .ra(h[7:0]), .rd(obj_dot1));
wire [7:0] obj_dot = side ? obj_dot0 : obj_dot1;

// text: 32 x 32 of 8 x 8, two bytes each
wire [7:0] tx = flip ? ~h[7:0] : h[7:0];
wire [7:0] ty = flip ? ~v[7:0] : v[7:0];
reg  [7:0] t_code;
reg  [7:0] t_attr;
assign text_a = {ty[7:3], tx[7:3], div >= 3'd2};
always @(posedge clk) begin
	if (div == 3'd1) t_code <= text_q;
	if (div == 3'd3) t_attr <= text_q;
end
wire [7:0] text_byte;
sdpram #(14) text_rom (.clk(clk), .we(text_wr), .wa(dl_a), .wd(dl_d), .ra({~tx[2], t_attr[1:0], t_code, ty[2:0]}), .rd(text_byte));
wire [1:0] text_dot = {text_byte[{1'b1, ~tx[1:0]}], text_byte[{1'b0, ~tx[1:0]}]};

wire [8:0] colour = (text_dot != 0)     ? {3'b000, t_attr[7:4], text_dot} :
                    (obj_dot[3:0] != 0) ? {2'b01, obj_dot[6:0]} :
                                          {1'b1, bg_dot};
wire [7:0] rg, b;
sdpram #(9) prom_b  (.clk(clk), .we(prom_wr & ~dl_a[9]), .wa(dl_a[8:0]), .wd(dl_d), .ra(colour), .rd(b));
sdpram #(9) prom_rg (.clk(clk), .we(prom_wr &  dl_a[9]), .wa(dl_a[8:0]), .wd(dl_d), .ra(colour), .rd(rg));
assign rgb = {{2{rg[3:0]}}, {2{rg[7:4]}}, {2{b[3:0]}}};

endmodule
