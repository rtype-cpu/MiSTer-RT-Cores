//============================================================================
//  Joinem (Global, 1983), Uncle Poo (Diatec, 1983), Lover Boy (G.T, 1983) and
//  Super Triv (Nova du Canada, 1985)
//
//  Two Z80 and an AY-3-8910. Super Triv is a conversion of the board of Jack
//  the Giantkiller, the others are a later design made from it: 3 bits for
//  each dot, colours from PROMs, columns that scroll.
//
//  0000 program                      0000 program
//  8000 RAM (Uncle Poo to 97FF)      4000 RAM
//  B000 sprites                      B600 colours
//  B080 scroll of the columns        C000 questions
//  B400 command for the sound        D000 program
//  B500-B505 switches and controls
//  B506 picture upright, B507 turned, by a read or a write
//  B700 3-4 colour bank, 5 frame interrupt on, 7 picture turned
//  B800 characters, BC00 their colours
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
	input             clk,            // DOT x 6 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where a processor does something
	output            cpu_step,
	input             irq_ext,        // the test bench gives every interrupt
	input             no_filter,      // sound without the capacitors
	input             real_timer,     // Super Triv: MAME with a corrected sound timer
`endif
	input             reset,
	input             pause,          // a wish, see stopped
	output reg        stopped = 0,    // the game stands still, begins and ends between two pictures
	input             as_mame,        // simulation: interrupts and sound clocks as in MAME
	input       [1:0] game,           // 0 Joinem, 1 Uncle Poo, 2 Lover Boy, 3 Super Triv

	// 00000 program 0000, 08000 program C000, 0C000 sound program, 0E000 pictures
	// (3 x 2000), 14000 colour PROMs low and high half, 18000 questions
	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1, dsw2, in0, in1, in2, in3,
	input             turn,           // picture turned by 180 degrees (added)
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix = 0,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

`ifndef VERILATOR
wire irq_ext = 0, no_filter = 0, real_timer = 0;
`endif
wire jack = game == 2'd3;
wire poo  = game == 2'd1;

// ---------------------------------------------------------------- clocks

reg  [2:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

// steps of half a Z80 clock: 6 MHz
reg  [2:0] cdiv = 0;
reg        step = 0, half = 0;
always @(posedge clk) begin
	step <= 0;
	if (!stopped) begin
		cdiv <= (cdiv == DOT - 1) ? 3'd0 : cdiv + 1'd1;
		if (cdiv == DOT - 1) begin step <= 1; half <= ~half; end
	end
end
wire cen_p = step &  half;
wire cen_n = step & ~half;

reg  [7:0] mdi;
reg        nmi = 0, irq = 0;
wire       wait_n;
reg        rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;

// The simulation gives the processor its inputs half a cycle early, so that
// nothing of it has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_nmi = 1, c_int = 1, c_wait = 1;
reg [7:0] c_mdi = 0;
wire      c_n = ~c_p;
always @(posedge cpu_clk) begin
	if (step) c_p <= ~half;
	{c_mdi, c_nmi, c_int, c_wait} <= {mdi, ~nmi, ~irq, wait_n};
end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n;
wire [7:0] c_mdi = mdi;
wire       c_nmi = ~nmi, c_int = ~irq, c_wait = wait_n;
`endif

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_start, picture_end, irq_line;
timing timing
(
	.clk(clk), .ce_pix(ce_pix), .tall(poo), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start), .picture_end(picture_end), .irq_line(irq_line),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(c_wait), .INT_n(c_int), .NMI_n(c_nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(rfsh_n), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire inta    = ~m1_n & ~iorq_n;
wire mwr_now = ~mreq_n & ~wr_n;
wire mrd_now = ~mreq_n & ~rd_n;
reg  mwr_old = 0, mrd_old = 0;
always @(posedge clk) {mwr_old, mrd_old} <= {mwr_now, mrd_now};
wire mwr = mwr_now & ~mwr_old;
wire mrd = mrd_now & ~mrd_old;

wire sel_low  = jack ? ma[15:14] == 2'b00 : !ma[15];
wire sel_ram  = jack ? ma[15:13] == 3'b010 : ma[15:12] == 4'h8 || (poo && ma[15:11] == 5'b1001_0);
wire sel_spr  = ma[15:8]  == 8'hB0;
wire sel_snd  = ma == 16'hB400;
wire sel_in   = ma[15:3]  == 13'h16A0;        // B500-B507
wire sel_pal  = jack && ma[15:5] == 11'h5B0;  // B600-B61F
wire sel_ctl  = !jack && ma == 16'hB700;
wire sel_vram = ma[15:10] == 6'b1011_10;
wire sel_cram = ma[15:10] == 6'b1011_11;
wire sel_q    = jack && ma[15:12] == 4'hC;
wire sel_high = jack && ma[15:14] == 2'b11 && !sel_q;

// Board of Jack: outside the blanking the processor waits for the character
// and colour RAM, and in the last 8 dots of a line's blanking too
wire open = v < 9'd16 || v >= 9'd240 || (h[8] && h < 9'd376);
assign wait_n = ~(jack && !as_mame && !mreq_n && rfsh_n && (sel_vram | sel_cram) && !open);

// Super Triv: the first 16 KB are scrambled
function [7:0] plain(input [7:0] d, input a2, a12);
	plain = a2 ? {d[7], d[2], d[5], d[1], d[3], d[6], d[4], ~d[0]}
	           : {d[0] ^ a12, d[2], d[5], d[1], d[3], d[6], d[4], d[7] ^ a12};
endfunction

wire [7:0] rom_q, high_q, ram_q, spr_q, vram_q, cram_q, quest_q;
reg  [7:0] in_q;
always_comb case (ma[2:0])
	0: in_q = dsw1;
	1: in_q = dsw2;
	2: in_q = in0;
	3: in_q = in1;
	4: in_q = in2;
	5: in_q = jack ? in3 : 8'h00;
	default: in_q = 8'h00;
endcase

always @(posedge clk) mdi <=
	inta     ? 8'hFF :
	sel_low  ? (jack ? plain(rom_q, ma[2], ma[12]) : rom_q) :
	sel_ram  ? ram_q  :
	sel_spr  ? spr_q  :
	sel_in   ? in_q   :
	sel_vram ? vram_q :
	sel_cram ? cram_q :
	sel_q    ? quest_q :
	sel_high ? high_q : 8'h00;

dpram #(15) rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[18:15] == 0),     .a_dout(), .b_addr(ma[14:0]), .b_dout(rom_q));
dpram #(14) high(.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[18:14] == 5'd2),  .a_dout(), .b_addr(ma[13:0]), .b_dout(high_q));

// The RAMs are cleared before the start, as MAME has them
reg  [12:0] clr = 0;
always @(posedge clk) clr <= reset ? clr + 1'd1 : 13'd0;
wire [12:0] ram_a = reset ? clr : ma[12:0];
wire  [7:0] ram_d = reset ? 8'h00 : mdo;

wire [9:0] va;
wire [7:0] vq, cq, sa, sq;
dpram #(13) ram      (.clk(clk), .a_addr(ram_a),      .a_din(ram_d), .a_we(reset | (mwr & sel_ram)),           .a_dout(ram_q),  .b_addr(13'd0), .b_dout());
dpram #(8)  sprites  (.clk(clk), .a_addr(ram_a[7:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_spr & ~jack)),   .a_dout(spr_q),  .b_addr(sa),    .b_dout(sq));
dpram #(10) charram  (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_vram)),          .a_dout(vram_q), .b_addr(va),    .b_dout(vq));
dpram #(10) colourram(.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_cram)),          .a_dout(cram_q), .b_addr(va),    .b_dout(cq));

questions questions
(
	.clk(clk), .reset(reset), .rom_wr(rom_wr && rom_addr >= 19'h18000 && rom_addr < 19'h68000), .rom_addr(rom_addr - 19'h18000), .rom_data(rom_data),
	.rd(mrd & sel_q), .a(ma[11:0]), .q(quest_q)
);

// ---------------------------------------------------------------- interrupts and latches

reg  [7:0] control = 0;
reg        flip = 0;
wire       w_snd = mwr & sel_snd, w_ctl = mwr & sel_ctl;
wire       w_flip = (mwr | mrd) & sel_in & ma[2] & ma[1];

// Interrupt that sets the speed of Joinem, Uncle Poo and Lover Boy. The board is
// not known. MAME guesses 250 Hz. The counters of Jack's board have one bit that
// comes near to it: 32 lines, 4 edges in each picture, 236.7 Hz.
reg [13:0] tick = 0;
wire       tick_end = tick == 14'd11999;
always @(posedge clk) if (!rst_n) tick <= 0; else if (cen_p) tick <= tick_end ? 14'd0 : tick + 1'd1;
// Pause only at line 250, always the same place and with no interrupt on the way, so the game never notices it
always @(posedge clk) if (reset) stopped <= 0; else if (line_start && v == 9'd249) stopped <= pause;

wire own_irq = ~irq_ext;
wire irq_set = jack ? picture_end : as_mame ? (cen_p & tick_end) : irq_line;

always @(posedge clk) begin
	if (w_ctl) begin control <= mdo; flip <= mdo[7]; end
	if (w_flip) flip <= ma[0];

	if (irq_set & ~stopped & own_irq) irq <= 1;
	else if (inta) irq <= 0;

	if (picture_end & ~stopped & own_irq) nmi <= !jack & control[5];
	else if (line_start & own_irq) nmi <= 0;

	if (reset) begin control <= 0; flip <= 0; irq <= 0; nmi <= 0; end
end

// ---------------------------------------------------------------- sound

sound sound
(
	.clk(clk), .step(step), .half(half), .reset_n(rst_n), .clear(reset), .as_mame(as_mame), .timer_a(jack), .simple_timer(!game[1]),
`ifdef VERILATOR
	.cpu_clk(cpu_clk), .irq_ext(irq_ext), .no_filter(no_filter), .real_timer(real_timer),
`endif
	.rom_wr(rom_wr && rom_addr[18:13] == 6'd6), .rom_addr(rom_addr[12:0]), .rom_data(rom_data),
	.cmd_wr(w_snd), .cmd(mdo), .audio(audio)
);

// ---------------------------------------------------------------- picture

wire [12:0] gfx_a;
wire  [7:0] g2, g1, g0, pen;
dpram #(13) gfx2 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[18:13] == 6'd7), .a_dout(), .b_addr(gfx_a), .b_dout(g2));
dpram #(13) gfx1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[18:13] == 6'd8), .a_dout(), .b_addr(gfx_a), .b_dout(g1));
dpram #(13) gfx0 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[18:13] == 6'd9), .a_dout(), .b_addr(gfx_a), .b_dout(g0));

video video
(
	.clk(clk), .ce_pix(ce_pix), .jack(jack), .sprites_on(!jack), .v(v), .h(h[7:0]), .line_start(line_start), .flip(flip ^ turn),
	.bank(poo ? control[4:3] : 2'd0),
	.vram_a(va), .vram_q(vq), .cram_q(cq), .sram_a(sa), .sram_q(sq), .gfx_a(gfx_a), .gfx_q({g2, g1, g0}), .pen(pen)
);

// colour: bits 7-6 blue, 5-3 green, 2-0 red, from two PROMs or from RAM (inverted)
reg [3:0] prom_l[0:255], prom_h[0:255];
reg [7:0] pal[0:31];
reg [7:0] colour;
reg       new_dot = 0;     // the colour is read once for each dot, so a write to the colour RAM never changes it at the edge
always @(posedge clk) begin
	new_dot <= ce_pix;
	if (rom_wr && rom_addr[18:8] == 11'h140) prom_l[rom_addr[7:0]] <= rom_data[3:0];
	if (rom_wr && rom_addr[18:8] == 11'h141) prom_h[rom_addr[7:0]] <= rom_data[3:0];
	if (reset) pal[clr[4:0]] <= 8'hFF;
	else if (mwr & sel_pal) pal[ma[4:0]] <= mdo;
	if (new_dot) colour <= jack ? ~pal[{pen[5:3], pen[1:0]}] : {prom_h[pen], prom_l[pen]};
end

// 1 kOhm, 470 and 220 ohm. Blue has only 470 and 220 ohm, full blue is as strong as full red and green, so white is white
wire [7:0] r = (colour[0] ? 8'h21 : 8'h00) + (colour[1] ? 8'h47 : 8'h00) + (colour[2] ? 8'h97 : 8'h00);
wire [7:0] g = (colour[3] ? 8'h21 : 8'h00) + (colour[4] ? 8'h47 : 8'h00) + (colour[5] ? 8'h97 : 8'h00);
wire [7:0] b = (colour[6] ? 8'h52 : 8'h00) + (colour[7] ? 8'hAD : 8'h00);
assign rgb = {r, g, b};

endmodule
