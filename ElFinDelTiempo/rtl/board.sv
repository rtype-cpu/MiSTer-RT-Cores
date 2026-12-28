//============================================================================
//  El Fin Del Tiempo (Niemer / DIP S.A., 1981)
//
//  Z80 at 3.072 MHz with a picture circuit made after Galaxian's, and a 6802
//  with two AY-3-8910 for the sound.
//
//  8000 RAM, 8800-8803 8255, 9000 and 9400 inputs, A000 video RAM, B000 watchdog
//  B400 frame interrupt on    B800 bank bit 1
//  B401 coin counter 1        B801 bank bit 2
//  B402 coin counter 2        B802 colour of the fixed plane, green
//  B403 stars on              B803 the same, red
//  B404 always 1              B804 the same, blue
//  B405 side of the sky
//  B406 sky on
//  B407 bank bit 0
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
`ifdef VERILATOR
#(parameter DOT = 3)                  // clocks for each dot, fewer for speed
`else
#(parameter DOT = 8)
`endif
(
	input             clk,            // DOT x 6.144 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where the Z80 does something
	output            cpu_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,        // simulation: frame, sound flags, shots as in MAME

	// 00000 program, 06000 sound program, 08000 pictures (3 x 3000),
	// 11000 pictures of the fixed plane, 11800 colour PROM
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_9000,
	input       [7:0] in_9400,
	input             turn,
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix = 0,
	output reg [23:0] rgb,            // all of these change with ce_pix only, together
	output reg        hblank = 1, vblank = 1, hsync = 0, vsync = 0,
	output signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg  [2:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

reg        paused = 0;

// steps of half a Z80 clock: 6.144 MHz
reg  [2:0] cdiv = 0;
reg        step = 0, half = 0;
always @(posedge clk) begin
	step <= 0;
	if (!paused) begin
		cdiv <= (cdiv == DOT - 1) ? 3'd0 : cdiv + 1'd1;
		if (cdiv == DOT - 1) begin step <= 1; half <= ~half; end
	end
end
wire cen_p = step &  half;
wire cen_n = step & ~half;

// 14.31818 MHz / 8 = 49.152 MHz x 13125 / 360448
localparam [19:0] ADIV = 45056 * DOT;
reg  [18:0] aacc = 0;
reg         ce_ay = 0, ce_e = 0, ediv = 0;
wire [19:0] anext = aacc + 20'd13125;
always @(posedge clk) begin
	ce_ay <= 0; ce_e <= 0;
	if (!paused) begin
		if (anext >= ADIV) begin aacc <= anext - ADIV; ce_ay <= 1; ediv <= ~ediv; ce_e <= ediv; end
		else aacc <= anext[18:0];
	end
end

reg  [7:0] mdi;
reg        nmi = 0;
reg        rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;

// The simulation gives the processor its inputs half a cycle early, so that
// nothing of it has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_nmi = 1;
reg [7:0] c_mdi = 0;
wire      c_n = ~c_p;
always @(posedge cpu_clk) begin
	if (step) c_p <= ~half;
	{c_mdi, c_nmi} <= {mdi, ~nmi};
end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n;
wire [7:0] c_mdi = mdi;
wire       c_nmi = ~nmi;
`endif

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_start;
wire       hb, vb, hs, vs;
timing timing
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start),
	.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
wire picture_end = line_start & (v == 9'd239);

// A pause begins and ends at this place only, and lasts whole pictures: the
// game then goes on as if there had been none
wire frame = picture_end & ~pause;
always @(posedge clk) if (reset) paused <= 0; else if (picture_end) paused <= pause;

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m_mreq_n, m_wr_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(c_nmi), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(m_mreq_n), .IORQ_n(), .RD_n(), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~m_mreq_n & ~m_wr_n;
reg  mwr_old = 0;
always @(posedge clk) mwr_old <= mwr_now;
wire mwr = mwr_now & ~mwr_old;

wire sel_ram  = ma[15:11] == 5'b1000_0;
wire sel_ppi  = ma[15:10] == 6'b1000_10;
wire sel_90   = ma[15:10] == 6'b1001_00;
wire sel_94   = ma[15:10] == 6'b1001_01;
wire sel_vram = ma[15:12] == 4'hA;
wire sel_b4   = ma[15:10] == 6'b1011_01;
wire sel_b8   = ma[15:10] == 6'b1011_10;

wire [7:0] rom_q, ram_q, vram_q;
reg  [7:0] ppi_a, ppi_b;
always @(posedge clk) mdi <=
	!ma[15]  ? (ma[14:13] == 2'b11 ? 8'h00 : rom_q) :
	sel_ram  ? ram_q  :
	sel_vram ? vram_q :
	sel_90   ? in_9000 :
	sel_94   ? in_9400 :
	sel_ppi  ? (ma[1:0] == 0 ? ppi_a : ma[1:0] == 1 ? ppi_b : 8'h00) : 8'h00;

dpram #(15) rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:15] == 0 && rom_addr[14:13] != 3), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(rom_q)
);

// The RAMs are cleared before the start, as MAME has them
reg  [11:0] clr = 0;
always @(posedge clk) clr <= reset ? clr + 1'd1 : 12'd0;
wire [11:0] ram_a = reset ? clr : ma[11:0];
wire  [7:0] ram_d = reset ? 8'h00 : mdo;

wire [11:0] va;
wire  [7:0] vq;
dpram #(11) ram      (.clk(clk), .a_addr(ram_a[10:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_ram)),  .a_dout(ram_q),  .b_addr(11'd0), .b_dout());
dpram #(12) videoram (.clk(clk), .a_addr(ram_a),       .a_din(ram_d), .a_we(reset | (mwr & sel_vram)), .a_dout(vram_q), .b_addr(va),    .b_dout(vq));

// 8255: only used with all ports as outputs; a write of the mode clears them
wire w_ppi = mwr & sel_ppi, w_b4 = mwr & sel_b4, w_b8 = mwr & sel_b8;
reg [7:0] b4 = 0, b8 = 0;
always @(posedge clk) begin
	if (w_ppi) case (ma[1:0])
		0: ppi_a <= mdo;
		1: ppi_b <= mdo;
		3: if (mdo[7] && !as_mame) begin ppi_a <= 0; ppi_b <= 0; end
		default: ;
	endcase
	if (w_b4) b4[ma[2:0]] <= mdo[0];
	if (w_b8) b8[ma[2:0]] <= mdo[0];
	if (!b4[0]) nmi <= 0;
	else if (frame) nmi <= 1;
	if (reset) begin ppi_a <= 0; ppi_b <= 0; b4 <= 0; b8 <= 0; nmi <= 0; end
end

// ---------------------------------------------------------------- sound

sound sound
(
	.clk(clk), .ce_ay(ce_ay), .ce_cpu(ce_e), .reset(~rst_n), .as_mame(as_mame),
	.rom_wr(rom_wr && rom_addr[16:13] == 4'd3), .rom_addr(rom_addr[12:0]), .rom_data(rom_data),
	.command(ppi_a), .strobe(ppi_b[3]), .audio(audio)
);

// ---------------------------------------------------------------- picture

wire [16:0] gl = rom_addr - 17'h08000;         // place in the pictures
wire [13:0] gfx_a;
wire  [7:0] g2, g1, g0, fq;
wire [10:0] fix_a;
dpram #(14) gfx2 (.clk(clk), .a_addr(gl[13:0]),               .a_din(rom_data), .a_we(rom_wr && gl < 17'h3000),                     .a_dout(), .b_addr(gfx_a), .b_dout(g2));
dpram #(14) gfx1 (.clk(clk), .a_addr(gl[13:0] - 14'h3000),    .a_din(rom_data), .a_we(rom_wr && gl >= 17'h3000 && gl < 17'h6000),   .a_dout(), .b_addr(gfx_a), .b_dout(g1));
dpram #(14) gfx0 (.clk(clk), .a_addr(gl[13:0] - 14'h2000),    .a_din(rom_data), .a_we(rom_wr && gl >= 17'h6000 && gl < 17'h9000),   .a_dout(), .b_addr(gfx_a), .b_dout(g0));
dpram #(11) gfxf (.clk(clk), .a_addr(rom_addr[10:0]),         .a_din(rom_data), .a_we(rom_wr && rom_addr[16:11] == 6'h22),          .a_dout(), .b_addr(fix_a), .b_dout(fq));

wire [7:0] pen;
wire       fixed, shot;
video video
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .v(v), .h(h[7:0]), .line_start(line_start), .turn(turn),
	.bank({b8[1:0], b4[7]}),
	.vram_a(va), .vram_q(vq), .gfx_a(gfx_a), .gfx_q({g2, g1, g0}), .fix_a(fix_a), .fix_q(fq),
	.pen(pen), .fixed(fixed), .shot(shot)
);

wire [5:0] star;
wire [7:0] sky;
background background
(
	.clk(clk), .ce_pix(ce_pix), .reset(reset), .pause(paused), .h(h), .v(v), .turn(turn),
	.stars_on(b4[3]), .sky_on(b4[6]), .sky_left(b4[5]), .star(star), .sky(sky)
);

reg [7:0] prom[0:255];
reg [7:0] prom_q;
always @(posedge clk) begin
	if (rom_wr && rom_addr[16:8] == 9'h118) prom[rom_addr[7:0]] <= rom_data;
	prom_q <= prom[pen];
end

wire [23:0] colour;
colours colours
(
	.clk(clk), .prom(prom_q), .solid(pen[2:0] != 0), .fixed(fixed), .fix_rgb({b8[4], b8[3], b8[2]}), .shot(shot),
	.star(star), .sky(sky), .rgb(colour)
);

always @(posedge clk) if (ce_pix) {rgb, hblank, vblank, hsync, vsync} <= {colour, hb, vb, hs, vs};

endmodule
