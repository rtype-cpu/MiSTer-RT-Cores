//============================================================================
//  Konami 051316 (PSAC): one 32x32 tile layer, rotated and zoomed
//
//  Two 24 bit counters walk through the layer, 1/2048 pixel per count. They
//  start from registers 0-1 (X) and 6-7 (Y), add 2-3 and 8-9 for every pixel
//  and 4-5 and A-B for every line. The chip gives the address of the pixel in
//  the graphics ROM and tells whether it lies inside the layer.
//
//  Written from the behaviour described in MAME's k051316.cpp and divebomb.cpp.
//  The chip's ROM test (registers C-D, E bit 0) is not used by this game and is
//  left out. "flip" is an addition: it walks through the picture backwards.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module psac
(
	input             clk,
	input             ce_pix,
	input             reset,

	input      [10:0] cpu_a,
	input       [7:0] cpu_d,
	input             ram_we,
	input             reg_we,
	output      [7:0] ram_q,

	input       [8:0] h,
	input       [8:0] v,
	input             flip,
	input             wrap,

	output     [17:0] rom_addr,     // for pixel h
	output            visible
);

localparam [8:0] LAST_LINE = 9'd263;

reg [7:0] r[0:15];
integer i;
always @(posedge clk)
	if (reset) for (i = 0; i < 16; i = i + 1) r[i] <= 0;
	else if (reg_we) r[cpu_a[3:0]] <= cpu_d;

wire [23:0] x0 = {r[0], r[1], 8'd0};
wire [23:0] y0 = {r[6], r[7], 8'd0};
wire [23:0] xh = {{8{r[2][7]}},  r[2],  r[3]};
wire [23:0] xv = {{8{r[4][7]}},  r[4],  r[5]};
wire [23:0] yh = {{8{r[8][7]}},  r[8],  r[9]};
wire [23:0] yv = {{8{r[10][7]}}, r[10], r[11]};

reg [23:0] xl, yl;                  // start of the line
reg [23:0] xs, ys;                  // first pixel shown on it
reg [23:0] x,  y;

// 223 = 256 - 32 - 1 and 254 = 256 - 2: last line and last pixel of the picture
reg [23:0] xv223, yv223, xh_first, yh_first;
always @(posedge clk) begin
	xv223    <= {xv[15:0], 8'd0} - {xv[18:0], 5'd0} - xv;
	yv223    <= {yv[15:0], 8'd0} - {yv[18:0], 5'd0} - yv;
	xh_first <= flip ? {xh[15:0], 8'd0} - {xh[22:0], 1'b0} : -xh;
	yh_first <= flip ? {yh[15:0], 8'd0} - {yh[22:0], 1'b0} : -yh;
end

always @(posedge clk) if (ce_pix) begin
	case (h)
		9'd320: if (v == LAST_LINE) begin
			xl <= x0;
			yl <= y0;
		end
		9'd321: if (v == LAST_LINE && flip) begin
			xl <= xl + xv223;
			yl <= yl + yv223;
		end
		9'd322: begin
			xs <= xl + xh_first;
			ys <= yl + yh_first;
		end
		9'd323: begin
			xl <= flip ? xl - xv : xl + xv;
			yl <= flip ? yl - yv : yl + yv;
		end
		default: ;
	endcase

	if (h == 9'd383) begin
		x <= xs;
		y <= ys;
	end
	else begin
		x <= flip ? x - xh : x + xh;
		y <= flip ? y - yh : y + yh;
	end
end

assign visible = wrap | ~|{x[23:20], y[23:20]};

wire [9:0] tile_a = {y[19:15], x[19:15]};
wire [7:0] code, color, ram_q0, ram_q1;
dpram #(10, 8) ram_code
(
	.clk(clk),
	.a_addr(cpu_a[9:0]), .a_din(cpu_d), .a_we(ram_we & ~cpu_a[10]), .a_dout(ram_q0),
	.b_addr(tile_a), .b_dout(code)
);
dpram #(10, 8) ram_color
(
	.clk(clk),
	.a_addr(cpu_a[9:0]), .a_din(cpu_d), .a_we(ram_we & cpu_a[10]), .a_dout(ram_q1),
	.b_addr(tile_a), .b_dout(color)
);
assign ram_q = cpu_a[10] ? ram_q1 : ram_q0;

wire flip_x = r[14][1] & color[6];
wire flip_y = r[14][2] & color[7];
assign rom_addr = {color[1:0], code, y[14:11] ^ {4{flip_y}}, x[14:11] ^ {4{flip_x}}};

endmodule
