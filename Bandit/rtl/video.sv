//============================================================================
//  Bandit picture: three tile layers, sprites, priority PROM, colours
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             reset,
	input             mame,        // simulation: MAME's order of the layers and not the PROM's

	input      [15:1] cpu_a,
	input      [15:0] cpu_d,
	input             cs_layer,    // 24xxxx
	input             cs_pal, cs_pal2, cs_spr,
	input       [1:0] we,
	output reg [15:0] q,
	input             copy,
	input       [2:0] pri,

	input             prom_wr,
	input       [9:0] prom_addr,
	input       [3:0] prom_data,

	input       [3:0] h_adj, v_adj,

	output      [3:0] rom_req,     // text, layer 1, layer 2, sprites
	output reg [21:3] rom_addr[0:3],
	input       [3:0] rom_gnt,
	input      [63:0] rom_q,
	input       [3:0] rom_ok,

	output            vbl_tick,
	output            m2h,         // a clock every 4 dots
	output reg        ce_pix = 0,
	output reg [23:0] rgb,
	output reg        hblank, vblank,
	output            vbl,         // not delayed
	output            hsync, vsync,
	output reg        late = 0
);

////////////////////   TIMING   ////////////////////

reg  [2:0] div = 0;
always @(posedge clk) begin div <= div + 1'd1; ce_pix <= (div == 3'd6); end

wire [8:0] h, v;
wire       line_end, hb, vb;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end),
	.hblank(hb), .vblank(vb), .hsync(hsync), .vsync(vsync)
);
assign vbl      = vb;
assign vbl_tick = line_end && (v == 9'd247);
assign m2h      = ce_pix && (h[1:0] == 2'd3);

wire       flip;
reg        start = 0, run, odd = 0;
reg  [7:0] y;
always @(posedge clk) begin
	start <= line_end;
	if (vbl_tick) odd <= ~odd;
end
wire [8:0] after = (v == 9'd271) ? 9'd0 : v + 1'd1;              // during start v is the line shown
always @* begin
	run = (after >= 9'd8) && (after < 9'd248);
	y   = flip ? ~after[7:0] : after[7:0];
end
wire [7:0] x = flip ? ~h[7:0] : h[7:0];
wire       bank = v[0];

////////////////////   LAYERS   ////////////////////

// 240000 text: registers, 242000 columns, 242400 rows, 244000 map; 246000 layer 1:
// registers, 248000, 248400, 24A000; 24C000 layer 2: registers, 24C800, 24CC00, 24D000
wire [2:0] c_ctl, c_col, c_row, c_map;
assign c_ctl = {cpu_a[15:11] == 5'b11000,  cpu_a[15:12] == 4'h6,       cpu_a[15:12] == 4'h0}       & {3{cs_layer}};
assign c_col = {cpu_a[15:10] == 6'b110010, cpu_a[15:10] == 6'b100000, cpu_a[15:10] == 6'b001000} & {3{cs_layer}};
assign c_row = {cpu_a[15:10] == 6'b110011, cpu_a[15:10] == 6'b100001, cpu_a[15:10] == 6'b001001} & {3{cs_layer}};
assign c_map = {cpu_a[15:11] == 5'b11010,  cpu_a[15:11] == 5'b10100,  cpu_a[15:13] == 3'b010}    & {3{cs_layer}};

wire [15:0] q_col[0:2], q_row[0:2], q_map[0:2], q_pal, q_pal2, q_spr;
wire [18:3] ra[0:3];
wire  [3:0] pen[0:3], col[0:3], busy;
wire  [2:0] turn;
assign flip = turn[0];                                  // the text chip turns the picture
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : layer
	bac06 #(.TEXT(i == 0), .HALF(i == 1), .AW(i == 0 ? 12 : 10)) chip
	(
		.clk(clk), .reset(reset), .cpu_a(cpu_a[12:1]), .cpu_d(cpu_d),
		.we_ctrl(we & {2{c_ctl[i]}}), .we_col(we & {2{c_col[i]}}), .we_row(we & {2{c_row[i]}}), .we_vram(we & {2{c_map[i]}}),
		.q_col(q_col[i]), .q_row(q_row[i]), .q_vram(q_map[i]), .mame(mame),
		.start(start), .run(run), .y(y), .bank(bank),
		.rom_req(rom_req[i]), .rom_addr(ra[i]), .rom_gnt(rom_gnt[i]), .rom_q(rom_q), .rom_ok(rom_ok[i]),
		.x(x), .pen(pen[i]), .colour(col[i]), .flip_bit(turn[i]), .busy(busy[i])
	);
end endgenerate

mxc06 sprites
(
	.clk(clk), .reset(reset), .cpu_a(cpu_a[10:1]), .cpu_d(cpu_d), .we(we & {2{cs_spr}}), .q(q_spr), .copy(copy),
	.start(start), .run(run), .y(y), .bank(bank), .odd(odd),
	.rom_req(rom_req[3]), .rom_addr(ra[3]), .rom_gnt(rom_gnt[3]), .rom_q(rom_q), .rom_ok(rom_ok[3]),
	.ce_pix(ce_pix), .clear(~hb), .x(x), .pen(pen[3]), .colour(col[3]), .busy(busy[3])
);

// 200000 text, 280000 layer 1, 300000 layer 2, 380000 sprites. Layer 2 has 2048 tiles.
always @* begin
	rom_addr[0] = {3'b100, 1'b0, ra[0][17:3]};
	rom_addr[1] = {3'b101, ra[1]};
	rom_addr[2] = {3'b110, 1'b0, ra[2][17:3]};
	rom_addr[3] = {3'b111, ra[3]};
end
always @(posedge clk) late <= start & (|busy);

////////////////////   MIXER   ////////////////////

reg [3:0] pt, p1, p2, ps, ct, c1, c2, cs, ct3, c13, c23, cs3, pt3, p13, p23, ps3;
wire [3:0] prom_q;
reg  [2:0] m;
ram1 #(10, 4) prom
(
	.clk(clk), .we(prom_wr), .waddr(prom_addr), .din(prom_data),
	.addr({pri, pt == 0, cs[3], ps == 0, c1[3], p1[3], p1[2:0] == 0, p2 == 0}), .dout(prom_q)
);
reg [1:0] sel;
always @* begin
	sel = prom_q[1:0];
	if (mame) begin
		if (pri == 7)      sel = (pt3 != 0) ? 2'd0 : (p23 != 0) ? 2'd3 : (ps3 != 0) ? 2'd1 : 2'd2;
		else if (pri == 0) sel = (pt3 != 0) ? 2'd0 : (ps3 != 0) ? 2'd1 : (p13 != 0) ? 2'd2 : 2'd3;
		else               sel = (ps3 != 0) ? 2'd1 : (pt3 != 0) ? 2'd0 : (p13 != 0) ? 2'd2 : 2'd3;
	end
end
reg [9:0] index;
always @(posedge clk) begin
	{pt, p1, p2, ps, ct, c1, c2, cs} <= {pen[0], pen[1], pen[2], pen[3], col[0], col[1], col[2], col[3]};
	{pt3, p13, p23, ps3, ct3, c13, c23, cs3} <= {pt, p1, p2, ps, ct, c1, c2, cs};
	case (sel)
		2'd0: index <= {2'd0, ct3, pt3};
		2'd1: index <= {2'd1, cs3, ps3};
		2'd2: index <= {2'd2, c13, p13};
		2'd3: index <= {2'd3, c23, p23};
	endcase
end
wire [15:0] gr, xb;
ram16 #(10) pal  (.clk(clk), .a_addr(cpu_a[10:1]), .a_din(cpu_d), .a_we(we & {2{cs_pal}}),  .a_dout(q_pal),  .b_addr(index), .b_dout(gr));
ram16 #(10) pal2 (.clk(clk), .a_addr(cpu_a[10:1]), .a_din(cpu_d), .a_we(we & {2{cs_pal2}}), .a_dout(q_pal2), .b_addr(index), .b_dout(xb));
always @(posedge clk) if (ce_pix) begin
	rgb <= (hb | vb) ? 24'd0 : {gr[7:0], gr[15:8], xb[7:0]};
	hblank <= hb; vblank <= vb;
end

////////////////////   READING   ////////////////////

always @* begin
	q = 16'h0000;                                       // the registers can only be written
	if (cs_pal)  q = q_pal;
	if (cs_pal2) q = q_pal2;
	if (cs_spr)  q = q_spr;
	for (int k = 0; k < 3; k++) begin
		if (c_col[k]) q = q_col[k];
		if (c_row[k]) q = q_row[k];
		if (c_map[k]) q = q_map[k];
	end
end

endmodule
