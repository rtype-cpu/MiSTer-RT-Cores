//============================================================================
//  Pro Baseball Skill Tryout (Data East, 1985)
//
//  Copyright (C) 2026 rtype-cpu
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//============================================================================

module tryout
#(parameter F = 1)                 // 1 = 48 MHz; the quick simulation runs with less
(
	input             clk,          // 48 MHz
	input             reset,
	input             pause,

	// all active low, as on the board
	input       [7:0] p1, p2,       // right left up down b1 b2 1 1, from bit 0
	input       [1:0] start_n,
	input       [1:0] coin_n,
	input             service_n,
	input       [7:0] dsw,

	input             turn,         // half turn of the picture (not on the board)
	input       [3:0] h_adj, v_adj, // place of the picture on the screen (not on the board)
	output            ce_pix,
	output reg        hblank, vblank, hsync, vsync,
	output reg  [7:0] r, g, b,

	output signed [15:0] audio,

	input             dl_wr,
	input      [17:0] dl_addr,
	input       [7:0] dl_data
);

//////////////////////////// clocks

reg [2:0] pdiv = 0;                 // 48 / 8  = 6 MHz
reg [4:0] mdiv = 0;                 // 48 / 24 = 2 MHz
reg [4:0] sdiv = 0;                 // 48 / 32 = 1.5 MHz
always @(posedge clk) begin
	pdiv <= ce_pix ? 3'd0 : pdiv + 1'd1;
	mdiv <= (mdiv == 24/F-1) ? 5'd0 : mdiv + 1'd1;
	sdiv <= (sdiv == 32/F-1) ? 5'd0 : sdiv + 1'd1;
end
assign ce_pix = pdiv == 8/F-1;
wire   ce_m   = mdiv == 24/F-1 && !pause;
wire   ce_s   = sdiv == 32/F-1 && !pause;

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing video_timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v),
	.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

//////////////////////////// main processor

wire [23:0] ma;
wire  [7:0] mdo;
wire        mrw;
reg   [7:0] mdi;
reg         nmi;

T65 maincpu
(
	.Mode(2'b00), .BCD_en(1'b1), .Res_n(~reset), .Enable(ce_m), .Clk(clk), .Rdy(1'b1),
	.Abort_n(1'b1), .IRQ_n(1'b1), .NMI_n(~nmi), .SO_n(1'b1),
	.R_W_n(mrw), .A(ma), .DI(mrw ? mdi : mdo), .DO(mdo)
);

wire mw      = ce_m & ~mrw;
wire ram_cs  = ma[15:11] == 5'b00000;            // 0000-07FF
wire tx_cs   = ma[15:11] == 5'b00010;            // 1000-17FF
wire bank_cs = ma[15:13] == 3'b001;              // 2000-3FFF
wire rom_cs  = ma[15] ^ ma[14];                  // 4000-BFFF
wire vec_cs  = &ma[15:4];                        // FFF0-FFFF, end of the ROM
wire sp0_cs  = ma[15:7] == 9'b1100_1000_0;       // C800-C87F
wire sp1_cs  = ma[15:7] == 9'b1100_1100_0;       // CC00-CC7F
wire bg_cs   = ma[15:11] == 5'b11010;            // D000-D7FF

wire [7:0] ram_q, tx_q, sp0_q, sp1_q, rom_q, bnk_q;

reg        bank;                                 // E302
reg        flip;                                 // E301
reg  [2:0] bg_bank;                              // E401
reg  [7:0] ctl0, ctl1, ctl2;                     // E402-E404
reg  [7:0] latch;                                // E414
reg        sirq;
wire       latch_rd;

always @(posedge clk) begin
	reg old_coin;
	// A coin or the service switch raises the NMI, the program takes it back.
	// The program looks at all three bits in its NMI routine only.
	old_coin <= &{coin_n, service_n};
	if(old_coin & ~&{coin_n, service_n}) nmi <= 1;
	if(latch_rd) sirq <= 0;
	if(mw) case(ma[15:0])
		16'hE301: flip    <= mdo[0];
		16'hE302: bank    <= mdo[0];
		16'hE401: bg_bank <= mdo[3:1];
		16'hE402: ctl0    <= mdo;
		16'hE403: ctl1    <= mdo;
		16'hE404: ctl2    <= mdo;
		16'hE414: begin latch <= mdo; sirq <= 1; end
		16'hE417: nmi     <= 0;
		default: ;
	endcase
	if(reset) begin
		nmi <= 0; flip <= 0; bank <= 0; bg_bank <= 0; sirq <= 0; latch <= 0;
		ctl0 <= 0; ctl1 <= 0; ctl2 <= 0;
		old_coin <= 1;
	end
end

always_comb begin
	mdi = 8'h00;
	if(ram_cs)  mdi = ram_q;
	if(tx_cs)   mdi = tx_q;
	if(bank_cs) mdi = bnk_q;
	if(rom_cs | vec_cs) mdi = rom_q;
	if(sp0_cs)  mdi = sp0_q;
	if(sp1_cs)  mdi = sp1_q;
	case(ma[15:0])
		16'hE000: mdi = dsw;
		16'hE001: mdi = p1;
		16'hE002: mdi = p2;
		16'hE003: mdi = {vb, 2'b11, coin_n[1], coin_n[0], service_n, start_n};
		default: ;
	endcase
end

wire [10:0] vtx_a;  wire [7:0] vtx_q;
wire  [6:0] vsp_a;  wire [7:0] vsp0_q, vsp1_q;
wire [13:0] vbg_a;  wire [7:0] vbg_q;

dpram #(11) wram(.clk(clk), .a_addr(ma[10:0]), .a_d(mdo), .a_we(mw & ram_cs), .a_q(ram_q), .b_addr(11'd0), .b_q());
dpram #(11) tram(.clk(clk), .a_addr(ma[10:0]), .a_d(mdo), .a_we(mw & tx_cs),  .a_q(tx_q),  .b_addr(vtx_a), .b_q(vtx_q));
dpram #(7)  sra0(.clk(clk), .a_addr(ma[6:0]),  .a_d(mdo), .a_we(mw & sp0_cs), .a_q(sp0_q), .b_addr(vsp_a), .b_q(vsp0_q));
dpram #(7)  sra1(.clk(clk), .a_addr(ma[6:0]),  .a_d(mdo), .a_we(mw & sp1_cs), .a_q(sp1_q), .b_addr(vsp_a), .b_q(vsp1_q));

// Background RAM, 8 banks of 2K. The first half of the even banks is the map,
// which is there once.
wire map_cs = ~bg_bank[0] & ~ma[10];
dpram #(14) bram(.clk(clk), .a_addr({map_cs ? 3'd0 : bg_bank, ma[10:0]}), .a_d(mdo), .a_we(mw & bg_cs), .a_q(), .b_addr(vbg_a), .b_q(vbg_q));

//////////////////////////// ROMs
//  00000 program 4000-BFFF   08000 banks   0C000 sound   10000 text
//  14000, 20000, 2C000 sprites (low to high plane)       38000 colours

rom #(15) prg(.clk(clk), .we(dl_wr && dl_addr[17:15] == 0),     .wa(dl_addr[14:0]), .wd(dl_data), .a({vec_cs | ma[15], ma[13:0]}), .q(rom_q));
rom #(14) bnk(.clk(clk), .we(dl_wr && dl_addr[17:14] == 4'h2),  .wa(dl_addr[13:0]), .wd(dl_data), .a({bank, ma[12:0]}), .q(bnk_q));

wire [13:0] chr_a;  wire [7:0] chr_q;
rom #(14) chr(.clk(clk), .we(dl_wr && dl_addr[17:14] == 4'h4),  .wa(dl_addr[13:0]), .wd(dl_data), .a(chr_a), .q(chr_q));

wire [15:0] spr_a;  wire [7:0] spr_q0, spr_q1, spr_q2;
wire [17:0] w0 = dl_addr - 18'h14000, w1 = dl_addr - 18'h20000, w2 = dl_addr - 18'h2C000;
rom #(16, 49152) sr0(.clk(clk), .we(dl_wr && w0 < 18'hC000), .wa(w0[15:0]), .wd(dl_data), .a(spr_a), .q(spr_q0));
rom #(16, 49152) sr1(.clk(clk), .we(dl_wr && w1 < 18'hC000), .wa(w1[15:0]), .wd(dl_data), .a(spr_a), .q(spr_q1));
rom #(16, 49152) sr2(.clk(clk), .we(dl_wr && w2 < 18'hC000), .wa(w2[15:0]), .wd(dl_data), .a(spr_a), .q(spr_q2));

reg [7:0] prom[32];
always @(posedge clk) if(dl_wr && dl_addr[17:5] == {4'hE, 9'd0}) prom[dl_addr[4:0]] <= dl_data;

//////////////////////////// picture

wire [4:0] pen;
video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .flip(flip), .turn(turn),
	.ctl0(ctl0), .ctl1(ctl1), .ctl2(ctl2),
	.bg_a(vbg_a), .bg_q(vbg_q), .tx_a(vtx_a), .tx_q(vtx_q),
	.sp_a(vsp_a), .sp0_q(vsp0_q), .sp1_q(vsp1_q),
	.chr_a(chr_a), .chr_q(chr_q), .spr_a(spr_a), .spr_q0(spr_q0), .spr_q1(spr_q1), .spr_q2(spr_q2),
	.pen(pen)
);

// 1K, 470 and 220 ohm on each gun
function [7:0] gun(input [2:0] x);
	gun = (x[0] ? 8'h21 : 8'h00) + (x[1] ? 8'h47 : 8'h00) + (x[2] ? 8'h97 : 8'h00);
endfunction

wire [7:0] col = prom[pen];
reg  hb1, vb1, hs1, vs1;
always @(posedge clk) if(ce_pix) begin
	{hb1, vb1, hs1, vs1} <= {hb, vb, hs, vs};
	{hblank, vblank, hsync, vsync} <= {hb1, vb1, hs1, vs1};
	r <= gun(col[2:0]);
	g <= gun(col[5:3]);
	b <= gun({col[7:6], 1'b0});
end

//////////////////////////// sound

sound sound
(
	.clk(clk), .ce(ce_s), .reset(reset), .v8(v[3]),
	.latch(latch), .irq(sirq), .latch_rd(latch_rd),
	.dl_wr(dl_wr && dl_addr[17:14] == 4'h3), .dl_addr(dl_addr[13:0]), .dl_data(dl_data),
	.audio(audio)
);

endmodule
