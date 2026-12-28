//============================================================================
//  Enerdyne ETI-92385 (1985) with the Jaleco NB-8202 video board:
//  Progressive Music Trivia
//
//  12 MHz crystal: dots 6 MHz, Z80 3 MHz, three AY-3-8912 1.5 MHz
//
//  Address decoding, read from the two PALs U9 and U10:
//  0000-7FFF ROM U16          8000-87FF battery RAM U14
//  8800-8FFF empty RAM socket U15
//  9000 w  0 turn picture, 1-2 colours (2 also characters), 3-4 question ROMs, 7 coin meter
//  9800 w  scroll             A000 w  interrupt taken
//  B000 rw data of the sound chips     B800 w  their control lines
//  C000-DFFF upper characters          E000-FFFF lower characters
//  I/O     question ROMs, 64 KB seen at a time
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module music_board
(
	input             clk,         // 48 MHz
`ifdef VERILATOR
	input             cpu_clk, ay_clk,      // have an edge only where the chip does something
	output            cpu_step, ay_step,
	input             nmi_frame,            // MAME: a coin takes the place of the interrupt of a picture
`endif
	input             reset,
	input             pause,
	input             as_mame,     // simulation: length of a picture as in MAME

	input             rom_wr,      // questions 0-3FFFF, program 40000, characters 48000-4BFFF, colours 4C000-4C1FF
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0, in1,    // ports of the third and second sound chip
	input             coin,
	input             osd_flip,
	input       [3:0] h_adj, v_adj,

	input             nv_wr,       // battery RAM from and to the SD card
	input      [10:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output     [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

`ifdef VERILATOR
localparam STEP = 5'd4;            // the simulation runs with 12 MHz
`else
localparam STEP = 5'd1;
wire   cpu_clk = clk, ay_clk = clk;
wire   nmi_frame = 0;
`endif

reg  [4:0] cnt = 0;
wire [4:0] cnt_n = cnt + STEP;
always @(posedge clk) cnt <= cnt_n;
assign ce_pix = cnt_n[2:0] == 0;
wire   cen_p  = (cnt_n[3:0] == 0) & ~pause;
wire   cen_n  = (cnt_n[3:0] == 8) & ~pause;
wire   cen_ay = (cnt_n == 0)      & ~pause;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        mreq_n, iorq_n, rd_n, wr_n, m1_n, vb_start;
reg         irq = 0, nmi = 0;

T80pa cpu
(
	.RESET_n(~reset), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(~nmi), .BUSRQ_n(1'b1), .OUT0(1'b0),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o(),
	.A(a), .DI(cpu_di), .DO(cpu_do)
);

// one clk long, a few clk after address and data
reg  [2:0] wr_d = 0;
wire       wr_now = ~wr_n & ~mreq_n;
always @(posedge clk) wr_d <= {wr_d[1:0], wr_now};
wire       mwr    = wr_d[1] & ~wr_d[2];

wire cs_rom  = ~a[15];
wire cs_ram  = a[15:11] == 5'b10000;
wire cs_ctl  = a[15:11] == 5'b10010;
wire cs_scr  = a[15:11] == 5'b10011;
wire cs_ack  = a[15:11] == 5'b10100;
wire cs_psg  = a[15:11] == 5'b10110;
wire cs_psgc = a[15:11] == 5'b10111;
wire cs_fg   = a[15:13] == 3'b110;
wire cs_bg   = a[15:13] == 3'b111;

// A picture every 1/61 s asks for an interrupt, a coin for an NMI
reg coin_old = 0, held = 0;
always @(posedge clk) begin
	coin_old <= coin;
	if (ce_pix && !pause) begin
		if (vb_start) begin irq <= ~nmi_frame; nmi <= nmi_frame; end
	end
	if ((~iorq_n & ~m1_n) || (mwr && cs_ack)) irq <= 0;
	if (coin && !coin_old) nmi <= 1;
	if (nmi && !m1_n && !mreq_n && a == 16'h0066) nmi <= 0;
	if (reset) {irq, nmi} <= 0;
end

////////////////////   MEMORY   ////////////////////

wire wr_q    = rom_wr && !rom_addr[18];
wire wr_prog = rom_wr && rom_addr[18:15] == 4'b1000;       // 40000
wire wr_char = rom_wr && rom_addr[18:14] == 5'b10010;      // 48000
wire wr_prom = rom_wr && rom_addr[18:9]  == 10'b1001100000;// 4C000

wire [7:0] rom_q, ram_q, fg_q, bg_q;
dpram #(15, 8) rom(.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(wr_prog), .a_dout(), .b_addr(a[14:0]), .b_dout(rom_q));

dpram2 #(11, 8) ram
(
	.clk(clk),
	.a_addr(a[10:0]), .a_din(cpu_do), .a_we(mwr & cs_ram), .a_dout(ram_q),
	.b_addr(nv_addr), .b_din(nv_din), .b_we(nv_wr),        .b_dout(nv_dout)
);

reg [7:0] ctl = 0, scroll = 0;
always @(posedge clk) begin
	if (mwr & cs_ctl) ctl    <= cpu_do;
	if (mwr & cs_scr) scroll <= cpu_do;
	if (reset) {ctl, scroll} <= 0;
end

reg [7:0] questions[0:262143];
reg [7:0] quest_q;
always @(posedge clk) begin
	if (wr_q) questions[rom_addr[17:0]] <= rom_data;
	quest_q <= questions[{ctl[4:3], a}];
end

////////////////////   SOUND   ////////////////////

// Data go through a latch. Control: chip 1 write 5, latch address 6; chip 2 write 3,
// latch 4; chip 3 write 0, latch 1; 2 puts the chips on the bus; 7 low is taken as their reset.
reg [7:0] psg_d = 0, psg_c = 0;
always @(posedge clk) begin
	if (mwr & cs_psg)  psg_d <= cpu_do;
	if (mwr & cs_psgc) psg_c <= cpu_do;
	if (reset) {psg_d, psg_c} <= 0;
end

wire [2:0] bdir = {psg_c[0], psg_c[3], psg_c[5]};
wire [2:0] bc1  = {psg_c[1], psg_c[4], psg_c[6]};
wire [7:0] psg_q[0:2];
wire [9:0] snd[0:2];
wire [7:0] port[0:2];
assign port[0] = 8'hFF, port[1] = in1, port[2] = in0;

genvar i;
generate for (i = 0; i < 3; i++) begin : chip
	reg [3:0] ad = 0;
	always @(posedge clk) if (reset) ad <= 0; else if (bdir[i] & bc1[i]) ad <= psg_d[3:0];
	// Levels and 16 envelope steps of an AY-3-8912; every output has 1 kOhm to ground
	jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay
	(
		.rst_n(~reset & psg_c[7]), .clk(ay_clk), .clk_en(cen_ay),
		.addr(ad), .cs_n(1'b0), .wr_n(~(bdir[i] & ~bc1[i])), .din(psg_d), .sel(1'b1), .dout(psg_q[i]),
		.sound(snd[i]), .A(), .B(), .C(), .sample(),
		.IOA_in(port[i]), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
	);
end endgenerate

wire [7:0] psg_bus = !psg_c[2] ? psg_d : (bc1[0] & ~bdir[0]) ? psg_q[0] : (bc1[1] & ~bdir[1]) ? psg_q[1] : (bc1[2] & ~bdir[2]) ? psg_q[2] : 8'hFF;

// The nine outputs have a mixing resistor each, so they add up
reg [11:0] mix = 0;
always @(posedge clk) mix <= snd[0] + snd[1] + snd[2];
assign audio = pause ? 16'd0 : {1'b0, mix, 3'd0};

////////////////////   READING   ////////////////////

always_comb begin
	if      (!iorq_n) cpu_di = m1_n ? quest_q : 8'hFF;
	else if (cs_rom)  cpu_di = rom_q;
	else if (cs_ram)  cpu_di = ram_q;
	else if (cs_psg)  cpu_di = psg_bus;
	else if (cs_fg)   cpu_di = fg_q;
	else if (cs_bg)   cpu_di = bg_q;
	else              cpu_di = 8'hFF;
end

////////////////////   PICTURE   ////////////////////

music_video video
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .hold(pause),
	.char_wr(wr_char), .prom_wr(wr_prom), .rom_addr(rom_addr[13:0]), .rom_data(rom_data),
	.cpu_a(a[10:0]), .cpu_do(cpu_do), .fg_wr(mwr & cs_fg), .bg_wr(mwr & cs_bg), .fg_q(fg_q), .bg_q(bg_q),
	.flip(ctl[0] ^ osd_flip), .pal(ctl[2:1]), .scroll(scroll), .vb_start(vb_start),
	.rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .h_adj(h_adj), .v_adj(v_adj)
);

`ifdef VERILATOR
assign cpu_step = cen_p | cen_n | reset;
assign ay_step  = cen_ay | reset;
`endif

endmodule
