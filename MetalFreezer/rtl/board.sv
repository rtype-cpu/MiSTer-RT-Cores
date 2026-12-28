//============================================================================
//  Seibu Kaihatsu Metal Freezer (1989)
//
//  Z80 at 6 MHz for the game, with a scrambled program. A Toshiba T5182 (a Z80
//  with its own program) at 3.58 MHz plays the sound on a YM2151 and counts
//  the coins.
//
//  clk is 48 MHz: 8 times the dot clock and the main CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, but only when div[1:0] is 3 or in reset
	input             bus_clk,      // clk, but only when div[1:0] is 2
	input             snd_clk,      // clk, but only when the sound CPU steps or in reset
	input             ym_clk,       // the same for the YM2151
	output      [2:0] div_o,
`endif
	input             reset,
	input             pause,
	input             mame_rate,    // simulation only, see video_timing.sv

	// 00000 main program (32 KB)  08000 songs (32 KB)  10000 main program, 4 banks (64 KB)
	// 20000 program of the T5182 (8 KB). The pictures are in the SDRAM, see video.sv
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	output            gfx_rd,
	output     [17:0] gfx_a,
	input             gfx_ok,
	input      [63:0] gfx_q,

	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [7:0] in_p1,
	input       [7:0] in_p2,
	input       [7:0] in_start,
	input       [1:0] coin,         // active high

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks
// The processors step on every fourth clock, their inputs change one clock
// before that. The simulation leaves out the clocks in between, to be faster.

reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 3'd7);
wire bus_step = (div[1:0] == 2'd2);
`ifdef VERILATOR
assign div_o = div;
wire cpu_step = 1;
`else
wire cpu_clk = clk, bus_clk = clk, snd_clk = clk, ym_clk = clk;
wire cpu_step = (div[1:0] == 2'd3);
`endif

wire [8:0] h, v;
wire       hb, vb, hs, vs;

// Pause starts and ends at one place of the picture, in line 200, so that no interrupt is
// lost or comes twice. Picture position changes there too, away from the sync pulses.
reg        paused = 0;
reg  [3:0] h_pos = 0, v_pos = 0;
wire       change = ce_pix && (v == 9'd200) && (h == 9'd128);
always @(posedge clk) begin
	if (change) begin paused <= pause; h_pos <= h_adj; v_pos <= v_adj; end
	if (reset) paused <= 0;
end
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .mame_rate(mame_rate), .h_adj(h_pos), .v_adj(v_pos),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Sound CPU: 7.15909 MHz half clocks out of 12 MHz, 105 steps in 176.
reg        run = 0, half = 0, s_half = 0, s_tick = 0;
reg  [7:0] frac = 0;
always @(posedge bus_clk) if (bus_step) begin
	run    <= ~paused;
	s_tick <= 0;
	if (~paused) begin
		half <= ~half;
		if (frac >= 8'd71) begin frac <= frac - 8'd71; s_tick <= 1; s_half <= ~s_half; end
		else                     frac <= frac + 8'd105;
	end
end
wire m_cen_p = cpu_step & run &  half;
wire m_cen_n = cpu_step & run & ~half;
wire s_cen_p = cpu_step & run & s_tick &  s_half;
wire s_cen_n = cpu_step & run & s_tick & ~s_half;

// YM2151, the same clock
reg  ym_half = 0;
wire ym_cen    = (div[1:0] == 2'd3) & run & s_tick & s_half;
wire ym_cen_p1 = ym_cen & ym_half;
always @(posedge clk) if (ym_cen) ym_half <= ~ym_half;

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (ce_pix && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
end
always @(posedge bus_clk) if (bus_step) rst_n <= &rst_cnt;

// ---------------------------------------------------------------- main CPU

wire [15:0] ma;
wire  [7:0] mdo;
reg   [7:0] mdi;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         int_n = 1;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(m_cen_p), .CEN_n(m_cen_n),
	.WAIT_n(1'b1), .INT_n(int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~mreq_n & ~wr_n;     // one clock long
reg  mwr_old = 0;
always @(posedge clk) mwr_old <= mwr_now;
wire mwr = mwr_now & ~mwr_old;

wire sel_tile  = (ma[15:12] == 4'hC);
wire sel_pal   = (ma[15:10] == 6'b110100);          // D000
wire sel_snd   = (ma[15:9] == 7'b1101010);          // D400
wire sel_io    = (ma[15:8] == 8'hD6);
wire sel_ctl   = (ma[15:8] == 8'hD7);

reg [7:0] out;      // 7 flip, 6-5 coin counters, 4 character bank, 3-2 program bank, 1 fixed part
reg [8:0] scroll;
always @(posedge clk) begin
	if (mwr && sel_ctl && ma[7:0] == 8'h00) out <= mdo;
	if (mwr && sel_io  && ma[4:0] == 5'h17) scroll[7:0] <= mdo;
	if (mwr && sel_io  && ma[4:0] == 5'h06) scroll[8]   <= mdo[0];
	if (!rst_n) begin out <= 0; scroll <= 0; end
end

// Interrupts: RST 10 at the end of the picture, RST 08 at line 0
reg  irq = 0, irq_end = 0;
wire line_start = ce_pix && (h == 9'd0);
always @(posedge clk) begin
	if (!iorq_n && !m1_n) irq <= 0;
	if (line_start && ~paused && v == 9'd240) begin irq <= 1; irq_end <= 1; end
	if (line_start && ~paused && v == 9'd0)   begin irq <= 1; irq_end <= 0; end
	if (!rst_n) irq <= 0;
end

// ---------------------------------------------------------------- program
// Opcodes and other bytes of the first 32 KB are scrambled in two ways.

wire [7:0] rom_q, bank_q, ram_q, snd_q;
dpram #(15) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:15] == 3'd0)), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(rom_q)
);
dpram #(16) bank_rom
(
	.clk(clk),
	.a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:16] == 2'd1)), .a_dout(),
	.b_addr({out[3:2], ma[13:0]}), .b_dout(bank_q)
);

function [7:0] swap; input [7:0] d; swap = {d[7], d[6], d[1], d[4], d[3], d[2], d[5], d[0]}; endfunction
wire [7:0] op_x = rom_q ^ {1'b0, ma[5] & ~ma[3], ma[10] & ~ma[9] & ma[3], 3'd0, (ma[10] ^ ma[9]) & ma[1], 1'b0};
wire [7:0] op_q = (ma[9] | ~ma[5] | ma[3]) ? swap(op_x) : op_x;
wire [7:0] da_x = rom_q ^ {1'b0, ma[5], 6'd0};
wire [7:0] da_q = (ma[9] | ~ma[5]) ? swap(da_x) : da_x;

reg vec_end;
always @(posedge bus_clk) if (bus_step) begin
	int_n <= ~irq;
	if (irq) vec_end <= irq_end;
	mdi <= !iorq_n ? (!m1_n ? (vec_end ? 8'hD7 : 8'hCF) : 8'hFF) :
	       !ma[15] ? (!m1_n ? op_q : da_q) :
	       !ma[14] ? bank_q :
	       sel_snd ? snd_q :
	       sel_io  ? ((ma[7:0] == 8'h00) ? in_p1 : (ma[7:0] == 8'h01) ? in_p2 : (ma[7:0] == 8'h02) ? in_start :
	                  (ma[7:0] == 8'h03) ? dsw1  : (ma[7:0] == 8'h04) ? dsw2  : 8'h00) :
	       sel_ctl ? {7'd0, snd_lock & (ma[7:0] == 8'h11)} : ram_q;
end

// ---------------------------------------------------------------- memory
// One memory answers the CPU for everything from C000. Characters and colours
// are also kept where the picture can read them.

reg  [9:0] dma = 0;                 // copies FE00-FFFF, the sprites
wire [7:0] dma_q;
dpram #(14) main_ram
(
	.clk(clk),
	.a_addr(ma[13:0]), .a_din(mdo), .a_we(mwr & ma[15] & ma[14]), .a_dout(ram_q),
	.b_addr({5'b11111, dma[8:0]}), .b_dout(dma_q)
);

wire [10:0] tile_a;
wire [15:0] tile_q;
dpram #(11) tile_code (.clk(clk), .a_addr(ma[11:1]), .a_din(mdo), .a_we(mwr & sel_tile & ~ma[0]), .a_dout(), .b_addr(tile_a), .b_dout(tile_q[15:8]));
dpram #(11) tile_attr (.clk(clk), .a_addr(ma[11:1]), .a_din(mdo), .a_we(mwr & sel_tile &  ma[0]), .a_dout(), .b_addr(tile_a), .b_dout(tile_q[7:0]));

wire  [8:0] pal_a;
wire [15:0] pal_q;
dpram #(9) pal_gr (.clk(clk), .a_addr(ma[8:0]), .a_din(mdo), .a_we(mwr & sel_pal & ~ma[9]), .a_dout(), .b_addr(pal_a), .b_dout(pal_q[7:0]));
dpram #(9) pal_b  (.clk(clk), .a_addr(ma[8:0]), .a_din(mdo), .a_we(mwr & sel_pal &  ma[9]), .a_dout(), .b_addr(pal_a), .b_dout(pal_q[15:8]));

// The sprites are copied once per picture, during the last line of it, so
// they are shown one picture later. MAME shows them at once.
reg        dma_we = 0;
reg  [8:0] dma_wa;
always @(posedge clk) begin
	if (ce_pix && ~paused && v == 9'd239 && h == 9'd300) dma <= 10'h200;
	else if (dma[9]) dma <= dma + 1'd1;
	dma_we <= dma[9];
	dma_wa <= dma[8:0];
end
wire  [6:0] obj_a;
wire [31:0] obj_q;
genvar i;
generate for (i = 0; i < 4; i = i + 1) begin : obj
	dpram #(7) list
	(
		.clk(clk), .a_addr(dma_wa[8:2]), .a_din(dma_q), .a_we(dma_we && dma_wa[1:0] == i), .a_dout(),
		.b_addr(obj_a), .b_dout(obj_q[31 - 8*i -: 8])
	);
end endgenerate

// ---------------------------------------------------------------- picture

wire black;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .flip(out[7]), .h(h), .v(v), .v_last(mame_rate ? 9'd255 : 9'd261),
	.scroll(scroll), .tile_bank(out[4]), .fixed_part(out[1]),
	.tile_a(tile_a), .tile_q(tile_q), .obj_a(obj_a), .obj_q(obj_q),
	.gfx_rd(gfx_rd), .gfx_a(gfx_a), .gfx_ok(gfx_ok), .gfx_q(gfx_q),
	.pal_a(pal_a), .black(black)
);

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb | black) ? 24'd0 : {{2{pal_q[3:0]}}, {2{pal_q[7:4]}}, {2{pal_q[11:8]}}};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

wire       snd_lock, ym_cs, ym_wr, ym_a0, ym_irq_n;
wire [7:0] ym_d, ym_q;
t5182 t5182
(
	.clk(clk), .cpu_clk(snd_clk), .bus_clk(bus_clk), .bus_step(bus_step), .cen_p(s_cen_p), .cen_n(s_cen_n), .rst_n(rst_n),
	.prog_wr(rom_wr & (rom_addr[17:13] == 5'b10000)), .song_wr(rom_wr & (rom_addr[17:15] == 3'd1)),
	.dl_a(rom_addr[14:0]), .dl_d(rom_data),
	.main_a(ma[6:0]), .main_d(mdo), .main_wr(mwr & sel_snd & ~ma[8] & ~ma[7]), .main_q(snd_q),
	.main_irq(mwr & sel_ctl & (ma[7:0] == 8'h10)), .main_unlock(mwr & sel_ctl & (ma[7:0] == 8'h12)),
	.main_lock(mwr & sel_ctl & (ma[7:0] == 8'h13)), .snd_lock(snd_lock),
	.coin(coin),
	.ym_cs(ym_cs), .ym_wr(ym_wr), .ym_a0(ym_a0), .ym_d(ym_d), .ym_q(ym_q), .ym_irq_n(ym_irq_n)
);

wire signed [15:0] left, right;
jt51 ym2151
(
	.rst(~rst_n), .clk(ym_clk), .cen(ym_cen), .cen_p1(ym_cen_p1),
	.cs_n(~ym_cs), .wr_n(~ym_wr), .a0(ym_a0), .din(ym_d), .dout(ym_q),
	.ct1(), .ct2(), .irq_n(ym_irq_n), .sample(), .left(), .right(), .xleft(left), .xright(right)
);

wire signed [16:0] both = left + right;
assign audio = paused ? 16'd0 : both[16:1];

endmodule
