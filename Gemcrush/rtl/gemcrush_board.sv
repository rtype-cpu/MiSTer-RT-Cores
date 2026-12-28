//============================================================================
//  Gemcrush (Star Fish, 1996)
//
//  Taito TC0091LVC (a Z80 with the picture part around it), YM2203 and 8255,
//  one 14 MHz crystal.
//
//  ROM image: 00000 program (40000, block RAM), 40000 patterns (80000, SDRAM).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module gemcrush_board
(
	input             clk,         // 56 MHz
	input             reset,
	input             pause_in,

	input             rom_wr,
	input      [19:0] rom_addr,
	input       [7:0] rom_data,

	input             as_mame,     // simulation: MAME's guesses in place of the board's rules

	input       [7:0] dsw,
	input       [7:0] in0,
	input       [7:0] in1,
	input       [7:0] in2,
	output      [1:0] lockout,

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            gfx_rd,
	output     [16:0] gfx_addr,
	input      [31:0] gfx_q,
	input             gfx_ok,

	output            ce_cpu,
	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// A pause starts and ends at the end of line 239, so the program sees no gap
// and gets every interrupt: the game goes on exactly as without the pause.
wire [8:0] h, v;
wire       line_end, line_early;
wire       vbl_tick = line_end && (v == 9'd239);
reg pause = 0;
always @(posedge clk) if (reset) pause <= 0; else if (vbl_tick) pause <= pause_in;

// 56 MHz / 8 = 7 MHz processor, / 16 = 3.5 MHz sound chip
reg [3:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
wire ce_p   = (div[2:0] == 3'd7) & ~pause;
wire ce_n   = (div[2:0] == 3'd3) & ~pause;
wire ce_snd = (div == 4'd15) & ~pause;
assign ce_cpu = ce_p;

////////////////////   VIDEO TIMING   ////////////////////

wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj), .ce_pix(ce_pix),
	.h(h), .v(v), .line_end(line_end), .line_early(line_early), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Interrupts at the end of the picture and at the start of line 0. T80 looks at
// the pin some clocks before the end of an instruction, so they come 4
// processor clocks early.
wire irq_tick = line_early && (v == 9'd239);
wire top_tick = line_early && (v == (as_mame ? 9'd255 : 9'd261));

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        int_ack = ~iorq_n & ~m1_n;
// T80 takes the address byte one clock after it has ended the acknowledge
reg   [3:0] ack_more = 0;
always @(posedge clk) if (int_ack) ack_more <= 4'd12; else if (ack_more != 0 && ~pause) ack_more <= ack_more - 1'd1;

reg [7:0] irq_vec[0:2];
reg [7:0] vec = 0;
reg [2:0] irq_en = 0;
reg [7:0] ram_bank[0:3];
reg [4:0] rom_bank = 0;
reg       irq = 0;

wire cs_rom = ~a[15];
wire cs_ram = (a[15:13] == 3'b100);
wire cs_ppi = (a[15:12] == 4'hA) & (a[11:2] == 0);
wire cs_ym  = (a[15:12] == 4'hA) & (a[11:1] == 11'b10);
wire cs_int = (a[15:9] == 7'b1111_111);                     // fe00-ffff
wire cs_vrg = cs_int & ~a[8];
wire cs_reg = cs_int & (a[8:4] == 5'b1_0000);
wire cs_win = (a[15:14] == 2'b11) & ~cs_int;                // c000-fdff, four windows

// 1x: video RAM, 80: colours, the rest is empty. (40 to 5f would be the bitmap
// that the program never uses.)
wire [7:0] win = ram_bank[a[13:12]];
wire cs_vram = cs_win & (win[7:4] == 4'h1);
wire cs_pal  = cs_win & (win == 8'h80);

// simulation: MAME's sound chip is busy for exactly 192 of its clocks after a write
reg [11:0] m_busy = 0;
always @(posedge clk) if (mem_wr & cs_ym & a[0]) m_busy <= 12'd3071; else if (m_busy != 0) m_busy <= m_busy - 1'd1;

wire [7:0] prg_q, ram_q, vram_q, pal_l_q, pal_h_q, vrg_q, ym_q;
reg  [7:0] reg_q;
always @* case (a[3:0])
	4'd0, 4'd1, 4'd2:       reg_q = irq_vec[a[1:0]];
	4'd3:                   reg_q = {5'd0, irq_en};
	4'd4, 4'd5, 4'd6, 4'd7: reg_q = ram_bank[a[1:0]];
	4'd8:                   reg_q = {3'd0, rom_bank};
	default:                reg_q = 8'h00;
endcase

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (int_ack || ack_more != 0) din = vec;
	else if (cs_rom)  din = prg_q;
	else if (cs_ram)  din = ram_q;
	else if (cs_vram) din = vram_q;
	else if (cs_pal)  din = a[0] ? pal_h_q : pal_l_q;
	else if (cs_ym)   din = {(as_mame & ~a[0]) ? (m_busy != 0) : ym_q[7], ym_q[6:0]};
	else if (cs_ppi)  case (a[1:0])
		2'd0:    din = in0;
		2'd1:    din = in1;
		2'd2:    din = in2;
		default: din = 8'hFF;
	endcase
	else if (cs_vrg)  din = vrg_q;
	else if (cs_reg)  din = reg_q;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(18) prg (.clk(clk), .we(rom_wr && rom_addr[19:18] == 2'd0), .waddr(rom_addr[17:0]), .din(rom_data),
	.addr((a[14:13] == 2'b11) ? {rom_bank, a[12:0]} : {3'd0, a[14:0]}), .dout(prg_q));
rom #(13) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[12:0]), .din(dout), .addr(a[12:0]), .dout(ram_q));
rom #(8)  vrg (.clk(clk), .we(mem_wr & cs_vrg), .waddr(a[7:0]), .din(dout), .addr(a[7:0]), .dout(vrg_q));

reg [31:0] tile_bank = 0;
reg  [7:0] ctrl = 0;
always @(posedge clk) begin
	// The interrupt stays until it is taken, the later one gives the address
	if (int_ack) irq <= 0;
	if (irq_tick & irq_en[2] & ~pause) begin irq <= 1; vec <= irq_vec[2]; end
	if (top_tick & irq_en[1] & ~pause) begin irq <= 1; vec <= irq_vec[1]; end

	if (mem_wr & cs_reg) case (a[3:0])
		4'd0, 4'd1, 4'd2:       irq_vec[a[1:0]] <= dout;
		4'd3:                   irq_en <= dout[2:0];
		4'd4, 4'd5, 4'd6, 4'd7: ram_bank[a[1:0]] <= dout;
		4'd8:                   rom_bank <= dout[4:0];
		default: ;
	endcase
	if (mem_wr & cs_vrg & (a[7:2] == 6'd0)) tile_bank[{a[1:0], 3'b000} +: 8] <= dout;
	if (mem_wr & cs_vrg & (a[7:0] == 8'd4)) ctrl <= dout;

	if (reset) begin
		irq <= 0; irq_en <= 0; rom_bank <= 0; tile_bank <= 0; ctrl <= 0;
		irq_vec[0] <= 0; irq_vec[1] <= 0; irq_vec[2] <= 0;
		ram_bank[0] <= 8'h80; ram_bank[1] <= 8'h80; ram_bank[2] <= 8'h80; ram_bank[3] <= 8'h80;
	end
end

////////////////////   PICTURE   ////////////////////

wire [7:0] c;
video video
(
	.clk(clk), .reset(reset), .as_mame(as_mame), .ce_pix(ce_pix), .h(h), .v(v), .line_end(line_end), .vbl_tick(vbl_tick),
	.tile_bank(tile_bank), .ctrl(ctrl),
	.a({win[3:0], a[11:0]}), .din(dout), .we(mem_wr & cs_vram), .q(vram_q),
	.gfx_rd(gfx_rd), .gfx_addr(gfx_addr), .gfx_q(gfx_q), .gfx_ok(gfx_ok), .color(c)
);

// xBGRBBBB GGGGRRRR, the bits in front are the lowest ones
wire [7:0] col_l, col_h;
dpram #(8) pal_l (.clk(clk), .a_addr(a[8:1]), .a_din(dout), .a_we(mem_wr & cs_pal & ~a[0]), .a_dout(pal_l_q), .b_addr(c), .b_dout(col_l));
dpram #(8) pal_h (.clk(clk), .a_addr(a[8:1]), .a_din(dout), .a_we(mem_wr & cs_pal &  a[0]), .a_dout(pal_h_q), .b_addr(c), .b_dout(col_h));
wire [4:0] r5 = {col_l[3:0], col_h[4]};
wire [4:0] g5 = {col_l[7:4], col_h[5]};
wire [4:0] b5 = {col_h[3:0], col_h[6]};

reg hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	{hb_d, vb_d, hs_d, vs_d} <= {hb, vb, hs, vs};
	{hblank, vblank, hsync, vsync} <= {hb_d, vb_d, hs_d, vs_d};
	rgb <= ctrl[5] ? {r5, r5[4:2], g5, g5[4:2], b5, b5[4:2]} : 24'd0;
end

////////////////////   SOUND   ////////////////////

// Port A drives the coin counters (bits 0 and 1) and coin lockouts (2 and 3),
// port B reads the switches.
wire signed [15:0] fm;
wire         [7:0] psg_a, psg_b, psg_c, pa_out;
reg          [7:0] ym_din;
reg                ym_a0, ym_cs_n = 1, ym_wr_n = 1;
always @(posedge clk) begin ym_din <= dout; ym_a0 <= a[0]; ym_cs_n <= ~(cs_ym & ~mreq_n); ym_wr_n <= wr_n; end
wire pa_oe;
jt03 ym2203
(
	.rst(reset), .clk(clk), .cen(ce_snd), .din(ym_din), .addr(ym_a0), .cs_n(ym_cs_n), .wr_n(ym_wr_n),
	.dout(ym_q), .irq_n(), .IOA_in(8'hFF), .IOB_in(dsw), .IOA_out(pa_out), .IOB_out(), .IOA_oe(pa_oe), .IOB_oe(),
	.psg_A(psg_a), .psg_B(psg_b), .psg_C(psg_c), .fm_snd(fm), .psg_snd(), .snd(), .snd_sample(), .debug_view()
);
assign lockout = pa_oe ? pa_out[3:2] : 2'b00;

// The two parts are as loud against each other as in MAME (no schematic is known), all of it twice as loud
wire         [9:0] psg = psg_a + psg_b + psg_c;
wire signed [18:0] fm_5  = 19'(fm) + (19'(fm) <<< 2);
wire signed [18:0] psg_s = $signed({3'b0, psg, 6'd0}) + $signed({8'b0, psg, 1'b0});
wire signed [18:0] mix   = (fm_5 >>> 3) + psg_s;
always @(posedge clk) audio <= pause ? 16'sd0 : (mix > 19'sd32767) ? 16'sh7FFF : (mix < -19'sd32768) ? 16'sh8000 : mix[15:0];

endmodule
