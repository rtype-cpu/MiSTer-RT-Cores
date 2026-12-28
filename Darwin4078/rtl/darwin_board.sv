//============================================================================
//  Darwin 4078 (Data East, 1986), boards 3002A and 3002B: 6809E at 1.5 MHz,
//  6809, YM2203 and YM3526 for the sound, 12 MHz crystal
//
//  ROM image: 00000 program at 4000 (C000), 0C000 program in banks (10000),
//  1C000 sound program (8000), 24000 text (2000), 26000 background (18000),
//  3E000 sprites (18000), 56000 colours (200).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module darwin_board #(parameter SHORT = 0)   // simulation of the program without a picture: 2 clocks per pixel, not 8
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1,       // 0800, all active low
	input       [7:0] in_p2,       // 0801, bit 7 is replaced
	input       [7:0] dsw1,        // 0802
	input       [7:0] dsw2,        // 0803, bits 5-7 are the coins
	input             flip_sw,     // switch 6 of the second block goes to the picture, not to the program

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output            ce_cpu,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 32 clocks (SHORT: 8) are one processor cycle and 4 pixels
localparam DW = SHORT ? 3 : 5;
reg [DW-1:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = &div[DW-3:0];

// A pause starts and ends with the vertical blanking. So the program always has
// whole pictures of time, and the blanking interrupt comes where it would have come.
wire line_end, frame_end;
reg  held = 0;
always @(posedge clk) if (reset) held <= 0; else if (frame_end) held <= pause;

wire   cen_d  = (div[DW-1 -: 2] == 2'd1) & ce_pix & ~held;
wire   cen_q  = (div[DW-1 -: 2] == 2'd2) & ce_pix & ~held;
wire   cen_e  = &div & ~held;
wire   ce_opl = &div[DW-2:0] & ~held;
assign ce_cpu = cen_e;

// the processors start on a cycle of their own
reg cpu_reset = 1;
always @(posedge clk) if (reset) cpu_reset <= 1; else if (&div) cpu_reset <= 0;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end), .frame_end(frame_end),
	.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, bank_q, ram_q, spr_q, fg_q, bg_q;
wire        rnw;
wire        wr = cen_e & ~rnw;

wire cs_spr = (a[15:8]  == 8'h00);
wire cs_reg = (a[15:2]  == 14'h0200);
wire cs_fg  = (a[15:10] == 6'b000100);
wire cs_bg  = (a[15:10] == 6'b000111);
wire cs_ram = (a[15:12] == 4'h1) & ~cs_fg & ~cs_bg;

// 0803 writes: bit 1 lets the vertical blanking make an NMI, bit 0 stops the
// interrupt that a coin makes. The program writes FF and reads the coins itself.
reg       nmi_on = 0, irq_off = 0, irq = 0, nmi = 0, coin_old = 0;
wire      coin = ~&dsw2[7:5];
reg [2:0] bank = 0, bg_color = 0;
reg [8:0] scroll = 0;
reg       flip = 0;
always @(posedge clk) begin
	if (cen_e) nmi <= 0;                                // a short pulse, the processor sees its edge
	if (frame_end & nmi_on & ~held) nmi <= 1;
	coin_old <= coin;
	if (coin & ~coin_old & ~irq_off) irq <= 1;
	if (irq_off) irq <= 0;
	if (wr & cs_reg) case (a[1:0])
		2'd0: scroll[7:0] <= dout;
		2'd1: {scroll[8], flip, bg_color, bank} <= dout;
		2'd3: {nmi_on, irq_off} <= dout[1:0];
		default: ;
	endcase
	if (reset) begin {nmi_on, irq_off, irq, nmi, flip, bg_color, bank} <= 0; scroll <= 0; end
end

reg [7:0] din;
always @(posedge clk) if (cen_d) begin
	din <= 8'h00;
	if (a[15] | a[14])  din <= prg_q;
	else if (a[13])     din <= bank_q;
	else if (cs_spr)    din <= spr_q;
	else if (cs_fg)     din <= fg_q;
	else if (cs_bg)     din <= bg_q;
	else if (cs_ram)    din <= ram_q;
	else if (cs_reg) case (a[1:0])
		2'd0: din <= in_p1;
		2'd1: din <= {~vb, in_p2[6:0]};
		2'd2: din <= dsw1;
		2'd3: din <= dsw2;
	endcase
end

mc6809is cpu
(
	.clk(clk), .cen_E(cen_e), .cen_Q(cen_q), .D(din), .DOut(dout), .ADDR(a), .RnW(rnw),
	.BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(),
	.nIRQ(~irq), .nFIRQ(1'b1), .nNMI(~nmi), .nHALT(1'b1), .nRESET(~cpu_reset), .nDMABREQ(1'b1)
);

wire  [7:0] prg_h, prg_l;
wire [18:0] bank_w = rom_addr - 19'h0C000;
wire [18:0] snd_w  = rom_addr - 19'h1C000;
rom #(15) prg_hi (.clk(clk), .we(rom_wr && rom_addr >= 19'h04000 && rom_addr < 19'h0C000), .waddr({~rom_addr[14], rom_addr[13:0]}), .din(rom_data),
	.addr(a[14:0]), .dout(prg_h));
rom #(14) prg_lo (.clk(clk), .we(rom_wr && rom_addr < 19'h04000), .waddr(rom_addr[13:0]), .din(rom_data), .addr(a[13:0]), .dout(prg_l));
assign prg_q = a[15] ? prg_h : prg_l;
rom #(16) prg_bank (.clk(clk), .we(rom_wr && bank_w < 19'h10000), .waddr(bank_w[15:0]), .din(rom_data), .addr({bank, a[12:0]}), .dout(bank_q));
rom #(12) ram (.clk(clk), .we(wr & cs_ram), .waddr(a[11:0]), .din(dout), .addr(a[11:0]), .dout(ram_q));

////////////////////   PICTURE   ////////////////////

wire [11:0] c;
video video
(
	.clk(clk), .ce_pix(ce_pix), .x(h[7:0]), .y(v), .hblank(hb), .line_end(line_end), .flip(flip ^ flip_sw), .scroll(scroll), .bg_color(bg_color),
	.a(a[9:0]), .din(dout), .spr_we(wr & cs_spr), .fg_we(wr & cs_fg), .bg_we(wr & cs_bg), .spr_q(spr_q), .fg_q(fg_q), .bg_q(bg_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .rgb(c)
);

// 2200, 1000, 470 and 220 ohm for the four bits of a colour
function [7:0] level(input [3:0] b);
	level = (b[0] ? 8'h0E : 8'h00) + (b[1] ? 8'h1F : 8'h00) + (b[2] ? 8'h43 : 8'h00) + (b[3] ? 8'h8F : 8'h00);
endfunction

reg [1:0] hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	hb_d <= {hb_d[0], hb}; vb_d <= {vb_d[0], vb}; hs_d <= {hs_d[0], hs}; vs_d <= {vs_d[0], vs};
	{hblank, vblank, hsync, vsync} <= {hb_d[1], vb_d[1], hs_d[1], vs_d[1]};
	rgb <= {level(c[3:0]), level(c[7:4]), level(c[11:8])};
end

////////////////////   SOUND   ////////////////////

sound sound
(
	.clk(clk), .reset(reset), .cpu_reset(cpu_reset), .cen_e(cen_e), .cen_q(cen_q), .cen_d(cen_d), .ce_ym(cen_e), .ce_opl(ce_opl), .pause(held),
	.latch_wr(wr & cs_reg & (a[1:0] == 2'd2)), .latch_d(dout),
	.rom_wr(rom_wr && snd_w < 19'h08000), .rom_addr(snd_w[14:0]), .rom_data(rom_data), .audio(audio)
);

endmodule
