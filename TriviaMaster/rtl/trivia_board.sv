//============================================================================
//  Jaleco NB-8201 (processor and sound) with NB-8202 (picture) and the Enerdyne
//  board for question ROMs: Trivia Master
//
//  12 MHz crystal: dots 6 MHz, Z80 3 MHz
//
//  0000-3FFF ROM                4000-43FF RAM
//  8000-87FF upper characters   8800-8FFF lower characters
//  9000 w  0 turn picture (cocktail only), 1-2 colours (2 also characters), 4-5 effects
//  9800 w  scroll               A000 w  tone, noise     A800 w  organ
//  B000 r  buttons              B800 r  switches, 7 is low between two pictures
//  C000-C002 w  address of a question byte    r  the byte
//
//  All six programs were read: noise and effects (A000 bits 4-7, A800 bits 4-5,
//  9000 bits 4-5) are never switched on, so they are not made here.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module trivia_board
(
	input             clk,         // 48 MHz
`ifdef VERILATOR
	input             snd_clk,     // stands still when the sound is not wanted
	input             cpu_clk,     // has an edge only where the processor does something
	output            cpu_step,
`endif
	input             reset,
	input             pause,
	output reg        halted = 0,  // the pause as it is carried out: from one start of a picture to another
	input             as_mame,     // simulation: times as in MAME

	input             rom_wr,      // questions 0-1FFFF, program 20000, characters 24000-27FFF, colours 28000 IC63, 28100 IC64
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0, in1,    // active low: 7-4 buttons 1-4, 3-0 service
	input       [7:0] dsw,         // 7 cocktail
	input             coin,
	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

`ifdef VERILATOR
localparam STEP = 5'd4;            // the simulation runs with 12 MHz
`else
localparam STEP = 5'd1;
wire   cpu_clk = clk, snd_clk = clk;
`endif

reg  [4:0] cnt = 0;
wire [4:0] cnt_n = cnt + STEP;
always @(posedge clk) cnt <= cnt_n;
assign ce_pix = cnt_n[2:0] == 0;
wire   cen_p  = (cnt_n[3:0] == 0) & ~halted;
wire   cen_n  = (cnt_n[3:0] == 8) & ~halted;
wire   cen_snd = (cnt_n == 0)     & ~halted;           // 1.5 MHz

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        mreq_n, iorq_n, rd_n, wr_n, m1_n, rfsh_n;
wire        vc, ram_free, tone_clk, frame;
reg         nmi = 0;

wire cs_rom = a[15:14] == 2'b00;
wire cs_ram = a[15:14] == 2'b01;
wire cs_fg  = a[15:11] == 5'b10000;
wire cs_bg  = a[15:11] == 5'b10001;
wire cs_ctl = a[15:11] == 5'b10010;
wire cs_scr = a[15:11] == 5'b10011;
wire cs_sa  = a[15:11] == 5'b10100;
wire cs_sb  = a[15:11] == 5'b10101;
wire cs_in  = a[15:11] == 5'b10110;
wire cs_dsw = a[15:11] == 5'b10111;
wire cs_q   = a[15:14] == 2'b11;

// The picture has the character RAM to itself while it draws
wire wait_n = ~((cs_fg | cs_bg) & ~mreq_n & rfsh_n & ~ram_free);

T80pa cpu
(
	.RESET_n(~reset), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(wait_n), .INT_n(1'b1), .NMI_n(~nmi), .BUSRQ_n(1'b1), .OUT0(1'b0),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(rfsh_n), .HALT_n(), .BUSAK_n(), .REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o(),
	.A(a), .DI(cpu_di), .DO(cpu_do)
);

// one clk long, a few clk after address and data
reg  [2:0] wr_d = 0;
wire       wr_now = ~wr_n & ~mreq_n;
always @(posedge clk) wr_d <= {wr_d[1:0], wr_now};
wire       mwr    = wr_d[1] & ~wr_d[2];

// The coin switch is taken over once a picture and asks for an NMI
always @(posedge clk) if (ce_pix && (frame || as_mame) && !halted) nmi <= coin & ~reset;

// A pause starts and ends at the same point of the picture. So the program
// goes on as if there had been none, and no picture is torn.
always @(posedge clk) if (reset) halted <= 0; else if (ce_pix && frame) halted <= pause;

////////////////////   MEMORY   ////////////////////

wire wr_q    = rom_wr && !rom_addr[17];
wire wr_prog = rom_wr && rom_addr[17:14] == 4'b1000;        // 20000
wire wr_char = rom_wr && rom_addr[17:14] == 4'b1001;        // 24000
wire wr_prom = rom_wr && rom_addr[17:9]  == 9'b101000000;   // 28000

wire [7:0] rom_q, ram_q, fg_q, bg_q;
dpram #(14, 8) rom(.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(wr_prog),      .a_dout(), .b_addr(a[13:0]), .b_dout(rom_q));
dpram #(10, 8) ram(.clk(clk), .a_addr(a[9:0]),         .a_din(cpu_do),   .a_we(mwr & cs_ram), .a_dout(), .b_addr(a[9:0]),  .b_dout(ram_q));

reg [7:0] ctl = 0, scroll = 0, snd_a = 8'h0F, snd_b = 8'h0F;
reg [16:0] qa = 0;
always @(posedge clk) begin
	if (mwr & cs_ctl) ctl    <= cpu_do;
	if (mwr & cs_scr) scroll <= cpu_do;
	if (mwr & cs_sa)  snd_a  <= cpu_do;
	if (mwr & cs_sb)  snd_b  <= cpu_do;
	if (mwr & cs_q) case (a[1:0])
		0: qa[7:0]  <= cpu_do;
		1: qa[15:8] <= cpu_do;
		2: qa[16]   <= cpu_do[0];
		default: ;
	endcase
	if (reset) begin ctl <= 0; scroll <= 0; snd_a <= 8'h0F; snd_b <= 8'h0F; end
end

reg [7:0] questions[0:131071];
reg [7:0] quest_q;
always @(posedge clk) begin
	if (wr_q) questions[rom_addr[16:0]] <= rom_data;
	quest_q <= questions[qa];
end

////////////////////   READING   ////////////////////

wire second = ctl[0] & dsw[7];                              // cocktail: the other side plays
always_comb begin
	if      (!iorq_n) cpu_di = 8'hFF;
	else if (cs_rom)  cpu_di = rom_q;
	else if (cs_ram)  cpu_di = ram_q;
	else if (cs_fg)   cpu_di = fg_q;
	else if (cs_bg)   cpu_di = bg_q;
	else if (cs_in)   cpu_di = second ? {in1[7:2], in0[1:0]} : in0;
	else if (cs_dsw)  cpu_di = {vc, dsw[6:0]};
	else if (cs_q)    cpu_di = quest_q;
	else              cpu_di = 8'hFF;
end

////////////////////   SOUND   ////////////////////

trivia_sound sound(.clk(snd_clk), .cen(cen_snd), .reset(reset), .tone_clk(tone_clk & ~halted), .a(snd_a), .b(snd_b), .audio(audio));

////////////////////   PICTURE   ////////////////////

nb8202 video
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame),
	.char_wr(wr_char), .prom_wr(wr_prom), .rom_addr(rom_addr[13:0]), .rom_data(rom_data),
	.cpu_a(a[10:0]), .cpu_do(cpu_do), .fg_wr(mwr & cs_fg), .bg_wr(mwr & cs_bg), .fg_q(fg_q), .bg_q(bg_q),
	.flip(second), .pal(ctl[2:1]), .scroll(scroll),
	.vc(vc), .ram_free(ram_free), .frame(frame), .tone_clk(tone_clk),
	.rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .h_adj(h_adj), .v_adj(v_adj)
);

`ifdef VERILATOR
assign cpu_step = cen_p | cen_n | reset;
`endif

endmodule
