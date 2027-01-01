//============================================================================
//  Quiz Punch (Space Computer / Ducksan, 1988)
//
//  Two Z80 at 4 MHz, YM2203, a 68705P5 with a 93C46, one layer of 16 x 16
//  tiles in 16 colours and one layer of text. Everything runs from 48 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module quizpun_board
(
	input             clk,            // 48 MHz
`ifdef VERILATOR
	input             cpu_clk, ym_clk, mcu_clk, pre,  // simulation: edges of clk only where the processors and the sound chip do something
	output            cpu_step, ym_step, mcu_step,
`endif
	input             reset,
	input             locked,           // clock steady
	input             second,           // Quiz Punch 2
	input             pause_in,
	output reg        pause = 0,
	output reg        looked = 0,       // one clock: the program has looked at the coin input in its interrupt

	// 00000 questions, 40000 tiles, 80000 Chinese characters (these to the SDRAM), A0000 program, A8000 AA000 AC000 letters,
	// AE000 sound program, BE000 68705
	input             rom_load,         // the file is coming
	input             rom_wr,
	input      [19:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input             nv_wr,
	input       [6:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,
	output            nv_changed,

	input       [7:0] in_dsw,         // 80
	input       [7:0] in_p,           // 90, active low
	input       [7:0] in_sys,         // A0, active low

	input             turn,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,          // 0 off, 1 6 %, 2 12 %
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio,

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

////////////////////   CLOCKS   ////////////////////

reg  [2:0] pdiv = 0;
always @(posedge clk) pdiv <= (pdiv == 3'd5) ? 3'd0 : pdiv + 1'd1;
wire ce_dot = pdiv == 3'd5;                                // 8 MHz

wire [9:0] h;
wire [8:0] v;
wire       around, line_end, frame_end, hb, vb;
wire [1:0] mode;
quizpun_timing beam
(
	.clk(clk), .ce_pix(ce_dot), .shorter(shorter), .mode(mode), .h_adj(h_adj), .v_adj(v_adj), .turn_in(turn), .turn(around),
	.h(h), .v(v), .line_end(line_end), .frame_end(frame_end),
	.hblank(hb), .vblank(vb), .hsync(hsync), .vsync(vsync)
);

// A pause begins and ends after the last line of a picture. The interrupt of the picture it begins with is kept, those until
// it ends are left out, and all clocks of the processors stand still: the game goes on as if there had been no pause.
always @(posedge clk) if (reset) pause <= 0; else if (frame_end) pause <= pause_in;
wire picture_end = frame_end & ~pause;

reg  [5:0] div = 0;                                        // 48 clocks: 1 us
reg        cen_p = 0, cen_n = 0, ce_mcu = 0, ce_ym = 0;
reg  [3:0] cpu = 0;
always @(posedge clk) begin
	{cen_p, cen_n, ce_mcu, ce_ym} <= 0;
	if (!pause) begin
		div <= (div == 6'd47) ? 6'd0 : div + 1'd1;
		cpu <= (cpu == 4'd11) ? 4'd0 : cpu + 1'd1;
		cen_p  <= cpu == 4'd0;
		cen_n  <= cpu == 4'd6;
		ce_ym  <= cpu == 4'd3;
		ce_mcu <= div == 6'd0;
	end
end

`ifdef VERILATOR
reg [2:0] ym_more = 0;
always @(posedge clk) ym_more <= {ym_more[1:0], ce_ym};
assign cpu_step = cen_p | cen_n;
reg [4:0] mcu_more = 0;
always @(posedge clk) if (ce_mcu) mcu_more <= 5'd20; else if (mcu_more != 0) mcu_more <= mcu_more - 1'd1;
assign mcu_step = ce_mcu | (|mcu_more);
assign ym_step  = ce_ym | (|ym_more);
`else
wire cpu_clk = clk, ym_clk = clk, mcu_clk = clk, pre = 1'b0;
`endif

////////////////////   MAIN PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, wait_n;
reg   [7:0] din;
reg         irq = 0, rst_n = 0;
wire        io_rd_end;
always @(posedge clk) rst_n <= ~(reset | (|again));

// With an empty EEPROM the program writes its first values, looks for 5A at port 90 and then stands still for good: the board
// had to be switched off and on. The core does that here. The only sign needed: port 90 is read before the first interrupt.
reg   [7:0] again = 0;
reg         ran = 0;
always @(posedge clk) begin
	if (~iorq_n & ~m1_n) ran <= 1;
	if (again != 0) again <= again - 1'd1;
	else if (io_rd_end & ~ran & in_p != 8'h5A) again <= 8'hFF;
	if (reset | ~rst_n) ran <= 0;
end

wire       c_rst_n, c_p, c_n, c_wait_n, c_irq;
wire [7:0] c_din;
hold #(13) cpu_in (.pre(pre), .d({rst_n, cen_p, cen_n, wait_n, irq, din}), .q({c_rst_n, c_p, c_n, c_wait_n, c_irq, c_din}));
T80pa maincpu
(
	.RESET_n(c_rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(c_wait_n), .INT_n(~c_irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(c_din), .DO(dout),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire io  = ~iorq_n & m1_n & (~rd_n | ~wr_n);
wire iow = io & ~wr_n;
wire mwr = ~mreq_n & ~wr_n;
wire mrd = ~mreq_n & ~rd_n;
reg  iow_l = 0, mwr_l = 0, mrd_l = 0, in90_l = 0;
wire in90 = io & ~rd_n & a[7:0] == 8'h90;
always @(posedge clk) in90_l <= in90;
assign io_rd_end = in90_l & ~in90;
always @(posedge clk) {iow_l, mwr_l, mrd_l} <= {iow, mwr, mrd};
wire iow_p = iow & ~iow_l;
wire mwr_p = mwr & ~mwr_l;

wire inA0 = io & ~rd_n & a[7:0] == 8'hA0;
// Its interrupt reads A0 for the start buttons, and before that for the coin, but only when coins are wanted: so the second of
// two reads after an interrupt was taken, and before port 40 is written, tells that the coin was looked at
reg       inA0_l = 0;
reg [1:0] reads = 0;
always @(posedge clk) begin
	inA0_l <= inA0;
	looked <= 0;
	if (~iorq_n & ~m1_n) reads <= 2'd1;
	else if (iow_p && a[7:0] == 8'h40) reads <= 0;
	else if (inA0_l & ~inA0 && reads != 0) begin reads <= (reads == 2'd1) ? 2'd2 : 2'd0; looked <= reads == 2'd2; end
	if (reset) reads <= 0;
end

wire sel_bank = a[15:13] == 3'b100;                        // 8000-9FFF
wire sel_text = a[15:13] == 3'b101;                        // A000-BFFF
wire sel_tile = a[15:12] == 4'hC;                          // C000-CFFF
wire sel_pal  = a[15:10] == 6'b110100;                     // D000-D3FF
wire sel_ram  = a[15:13] == 3'b111;                        // E000-FFFF

reg  [4:0] bank = 0;
reg  [3:0] pages = 0;
always @(posedge clk) begin
	if (iow_p) case (a[7:0])
		8'h40: irq <= 0;
		8'h60: bank <= dout[4:0];
		8'h70: pages <= dout[3:0];
		default: ;
	endcase
	if (picture_end) irq <= 1;
	if (reset | ~rst_n) begin irq <= 0; bank <= 0; pages <= 0; end
end

wire [7:0] rom_q, ram_q, text_q[0:3], tile_q[0:1], pal_q[0:1], prot_q;
reg  [7:0] bank_q = 0;
always @(posedge clk) begin
	if (!iorq_n) case (a[7:0])
		8'h80:   din <= in_dsw;
		8'h90:   din <= in_p;
		8'hA0:   din <= in_sys;
		8'hE0:   din <= prot_q;
		default: din <= 8'hFF;
	endcase
	else din <= !a[15]   ? rom_q :
	            sel_bank ? bank_q :
	            sel_text ? text_q[a[1:0]] :
	            sel_tile ? tile_q[a[0]] :
	            sel_pal  ? pal_q[a[0]] :
	            sel_ram  ? ram_q : 8'hFF;
end

rom #(15, 32768) prog (.clk(clk), .we(rom_wr && rom_addr[19:15] == 5'b10100), .wa(rom_addr[14:0]), .wd(rom_data), .a(a[14:0]), .q(rom_q));

// All memories are zero at power on, as in MAME; the board's are not, and the program clears them itself
reg  [12:0] clr = 0;
always @(posedge clk) clr <= reset ? clr + 1'd1 : 13'd0;
wire [12:0] wa = reset ? clr : a[12:0];
wire  [7:0] wd = reset ? 8'h00 : dout;
wire [10:0] text_a, tile_a;
wire  [7:0] text_b[0:3], tile_b[0:1], pal_b[0:1];
reg   [8:0] pen;
dpram #(13) ram (.clk(clk), .a_addr(wa), .a_din(wd), .a_we(reset | (mwr_p & sel_ram)), .a_dout(ram_q), .b_addr(13'd0), .b_dout());
generate
	genvar i;
	for (i = 0; i < 4; i = i + 1) begin : text
		dpram #(11) mem (.clk(clk), .a_addr(wa[12:2]), .a_din(wd), .a_we(reset | (mwr_p && sel_text && a[1:0] == i)), .a_dout(text_q[i]), .b_addr(text_a), .b_dout(text_b[i]));
	end
	for (i = 0; i < 2; i = i + 1) begin : tiles
		dpram #(11) mem (.clk(clk), .a_addr(wa[11:1]), .a_din(wd), .a_we(reset | (mwr_p && sel_tile && a[0] == i)), .a_dout(tile_q[i]), .b_addr(tile_a), .b_dout(tile_b[i]));
		dpram #(9)  pal (.clk(clk), .a_addr(wa[9:1]),  .a_din(wd), .a_we(reset | (mwr_p && sel_pal && a[0] == i)),  .a_dout(pal_q[i]),  .b_addr(pen),    .b_dout(pal_b[i]));
	end
endgenerate

protection protection
(
	.clk(clk), .mcu_clk(mcu_clk), .pre(pre), .ce(ce_mcu), .reset(reset), .second(second),
	.io(io && a[7:0] == 8'hE0), .io_wr(~wr_n), .din(dout), .dout(prot_q), .wait_n(wait_n),
	.rom_wr(rom_wr && rom_addr[19:11] == {8'hBE, 1'b0}), .rom_addr(rom_addr[10:0]), .rom_data(rom_data),
	.nv_wr(nv_wr), .nv_addr(nv_addr), .nv_din(nv_din), .nv_dout(nv_dout), .nv_changed(nv_changed)
);

wire [19:0] snd_a = rom_addr - 20'hAE000;
quizpun_sound sound
(
	.clk(clk), .cpu_clk(cpu_clk), .ym_clk(ym_clk), .pre(pre), .cen_p(cen_p), .cen_n(cen_n), .ce_ym(ce_ym), .reset(reset), .mute(pause),
	.irq_set(picture_end), .cmd_wr(iow_p && a[7:0] == 8'h50), .cmd(dout),
	.rom_wr(rom_wr && snd_a[19:16] == 0), .rom_addr(snd_a[15:0]), .rom_data(rom_data),
	.audio(audio)
);

////////////////////   PICTURE   ////////////////////

// One column of 16 dots is read while the one before is shown
wire [4:0] col = around ? 5'd23 - h[8:4] : h[8:4];
wire [7:0] y   = v[7:0] ^ {8{around}};
assign text_a = {pages[3:2], y[7:4], col};
assign tile_a = {pages[1:0], y[7:4], col};
wire [15:0] tile = {tile_b[1], tile_b[0]};
// Bit 11 turns the order of a tile's 16 lines round: left and right on the turned monitor. The evidence is the program's own
// pictures, whose frames and title only fit together this way; MAME does the same
wire  [3:0] tile_y = y[3:0] ^ {4{tile[11]}};

// Text: byte 2 has the colour in bits 4-7 and the kind of character in bits 2 and 3.
//   bit 3: Chinese, number in bits 0-11. bit 2: Latin, number in bits 0-7.
//   none:  Korean, three parts laid over each other: bits 0-6 first letter, 7-12 vowel, 13-17 last letter
wire [7:0] t2 = text_b[2];
wire       chinese = t2[3], latin = t2[2];
wire [17:0] kor = {t2[1:0], text_b[1], text_b[0]};
wire [7:0] n26 = latin ? text_b[0] : {1'b1, kor[6:0]};
wire [7:0] n27 = {2'b10, kor[12:7]};
wire [7:0] n28 = {3'b100, kor[17:13]};
wire [15:0] g26, g27, g28;
letters u26 (.clk(clk), .we(rom_wr && rom_addr[19:13] == 7'h54), .wa(rom_addr[12:0]), .wd(rom_data), .a({n26, y[3:0]}), .q(g26));
letters u27 (.clk(clk), .we(rom_wr && rom_addr[19:13] == 7'h55), .wa(rom_addr[12:0]), .wd(rom_data), .a({n27, y[3:0]}), .q(g27));
letters u28 (.clk(clk), .we(rom_wr && rom_addr[19:13] == 7'h56), .wa(rom_addr[12:0]), .wd(rom_data), .a({n28, y[3:0]}), .q(g28));

reg  [6:0] step = 0;                                       // clocks since the start of the column
always @(posedge clk) step <= (ce_dot && h[3:0] == 15) || line_end ? 7'd0 : step + {6'd0, ~&step};
wire       wanted = h < 10'd384;
wire       tile_req = wanted && step == 7'd4;
wire       chin_req = wanted && step == 7'd4 && chinese;

reg [63:0] tile_d;                                         // from the SDRAM
reg [15:0] chin_d;
reg [63:0] s_tile;                                         // shown now
reg [15:0] s_text;
reg  [3:0] s_col, s_tcol;
always @(posedge clk) if (ce_dot && h[3:0] == 15) begin
	s_tile <= tile_d;
	s_col  <= tile[15:12];
	s_text <= chinese ? chin_d : latin ? g26 : g26 | g27 | g28;
	s_tcol <= t2[7:4];
end

wire [3:0] dot  = h[3:0] ^ {4{around}};
// The program fills all 16 places of a text colour with one value and lets only place 1 pulse: that is the one in use
always @(posedge clk) pen <= s_text[dot] ? {1'b1, s_tcol, 4'd1} : {1'b0, s_col, s_tile[{dot, 2'b00} +: 4]};
wire [14:0] c = {pal_b[1][6:0], pal_b[0]};
reg [23:0] full;
always @(posedge clk) if (ce_dot) full <= {c[14:10], c[14:12], c[9:5], c[9:7], c[4:0], c[4:2]};

shorter shorten
(
	.clk(clk), .ce(ce_dot), .mode(mode), .h(h), .v(v), .c(full), .c_hb(hb), .c_vb(vb),
	.ce_pix(ce_pix), .o(rgb), .o_hb(hblank), .o_vb(vblank)
);

////////////////////   SDRAM   ////////////////////

localparam [1:0] NOBODY = 0, CPU = 1, TILE = 2, CHIN = 3;
wire  [2:0] phase;
wire [15:0] q0;
wire [63:0] q;
wire        q0_ok, q_ok, ready;
reg   [1:0] own = 0, own_old = 0;
reg         cpu_rq = 0, tile_rq = 0, chin_rq = 0, wr_rq = 0, ref_rq = 0;
reg  [17:0] cpu_ad;
reg  [19:0] wr_ad;
reg  [7:0]  wr_d;
reg   [8:0] ref_n = 0;
wire        turn_now = phase == 3'd7 && ready;
wire        cpu_go = cpu_rq, tile_go = ~cpu_go & tile_rq, chin_go = ~cpu_go & ~tile_go & chin_rq;
wire        rd = (cpu_go | tile_go | chin_go) & ~wr_rq;
wire [24:0] ad = wr_rq ? {5'd0, wr_ad} : cpu_go ? {7'd0, cpu_ad} : tile_go ? {5'd0, 2'b01, tile[10:0], tile_y, 3'b000} : {5'd0, 3'b100, text_b[1][3:0], text_b[0], y[3:0], 1'b0};
assign rom_wait = wr_rq | ~ready;

always @(posedge clk) begin
	ref_n <= (ref_n == 9'd299) ? 9'd0 : ref_n + 1'd1;
	if (turn_now) begin
		own_old <= own; own <= NOBODY;
		if (wr_rq) wr_rq <= 0;
		else if (cpu_go)  begin cpu_rq  <= 0; own <= CPU;  end
		else if (tile_go) begin tile_rq <= 0; own <= TILE; end
		else if (chin_go) begin chin_rq <= 0; own <= CHIN; end
		else ref_rq <= 0;
	end
	if (q0_ok && own == CPU)  bank_q <= cpu_ad[0] ? q0[15:8] : q0[7:0];
	if (q0_ok && own == CHIN) chin_d <= q0;
	if (q_ok && own_old == TILE) tile_d <= q;
	if (mrd & ~mrd_l & sel_bank) begin cpu_rq <= 1; cpu_ad <= {bank, a[12:0]}; end
	if (tile_req) tile_rq <= 1;
	if (chin_req) chin_rq <= 1;
	if (ref_n == 0) ref_rq <= 1;
	if (rom_wr && rom_addr[19:17] < 3'd5) begin wr_rq <= 1; wr_ad <= rom_addr; wr_d <= rom_data; end
	if (reset) begin cpu_rq <= 0; tile_rq <= 0; chin_rq <= 0; end
end

// The memory chip is started once more when the ROMs begin to load: whatever happened to it before, it is ready for them
reg         load_l = 0;
always @(posedge clk) load_l <= rom_load;

// Byte addresses as in the file
sdram sdram
(
	.clk(clk), .locked(locked & ~(rom_load & ~load_l)), .phase(phase), .rd(rd), .wr(wr_rq), .refresh(ref_rq), .addr(ad), .din(wr_d),
	.q0(q0), .q0_ok(q0_ok), .q(q), .q_ok(q_ok), .ready(ready),
	.SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQ(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);
endmodule

// 256 letters of 16 x 16 dots, two bytes a line. Address line 12 is inverted on the board
module letters
(
	input             clk,
	input             we,
	input      [12:0] wa,
	input       [7:0] wd,
	input      [11:0] a,
	output     [15:0] q
);
rom #(12, 4096) low  (.clk(clk), .we(we & ~wa[0]), .wa(wa[12:1]), .wd(wd), .a({~a[11], a[10:0]}), .q(q[7:0]));
rom #(12, 4096) high (.clk(clk), .we(we &  wa[0]), .wa(wa[12:1]), .wd(wd), .a({~a[11], a[10:0]}), .q(q[15:8]));
endmodule
