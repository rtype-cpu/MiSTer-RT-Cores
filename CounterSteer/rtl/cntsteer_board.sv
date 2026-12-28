//============================================================================
//  Counter Steer (Data East, 1985): two 6809E, a 6502 with two YM2149 and a
//  DAC for the sound, 12 MHz crystal
//
//  "Main" (MIX CPU in the game's own test) makes the sprites and the text,
//  "sub" (BACK CPU) reads the controls, runs the race and the turning map.
//
//  ROM image: 00000 main (8000), 08000 sub (C000), 14000 sound (2000),
//  16000 text (2000), 18000 sprites (18000), 30000 map tiles (10000),
//  40000 their third plane (8000), 48000 colours (300).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// SHORT is for the simulation, with a 6 MHz clock: 1 has the timing of MAME, 2 that of the core
module cntsteer_board #(parameter SHORT = 0)
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,
	output            halted,      // the pause: whole pictures from blanking to blanking, so the game goes on as if nothing happened

	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_dsw,      // sub 3000
	input       [7:0] in_steer,    // sub 3001, all of these active low
	input       [7:0] in_p1,       // sub 3002
	input       [6:0] in_coin,     // sub 3003, bits 0-2 also make an NMI

	input       [1:0] speed,       // of the two 6809: 0 1.5 MHz, 1 2 MHz, 2 1 MHz
	input             flip,        // not on the board: turns the picture by 180 degrees
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output            frame_end,   // start of the vertical blanking
	output signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

localparam [5:0] LAST0 = (SHORT == 1) ? 6'd2 : (SHORT == 2) ? 6'd3 : 6'd31;

reg [2:0] pdiv = 0;
reg [5:0] cdiv = 0, last = LAST0;
reg [5:0] at_d = 6'd1, at_q = 6'd1;
always @(posedge clk) begin
	pdiv <= pdiv + 1'd1;
	cdiv <= (cdiv == last) ? 6'd0 : cdiv + 1'd1;
	if (cdiv == last) begin                        // a new speed starts with a whole cycle
		if (SHORT == 1)         begin last <= 6'd2;  at_d <= 6'd1;  at_q <= 6'd1;  end
		else if (SHORT == 2)    begin last <= (speed == 2'd1) ? 6'd2 : (speed == 2'd2) ? 6'd5 : 6'd3; at_d <= 6'd1; at_q <= 6'd1; end
		else if (speed == 2'd1) begin last <= 6'd23; at_d <= 6'd11; at_q <= 6'd17; end
		else if (speed == 2'd2) begin last <= 6'd47; at_d <= 6'd23; at_q <= 6'd35; end
		else                    begin last <= 6'd31; at_d <= 6'd15; at_q <= 6'd23; end
	end
end
assign ce_pix = (SHORT != 0) | &pdiv;
wire   cen_d  = (cdiv == at_d) & ~halted;           // the memory has answered
wire   cen_q  = (cdiv == at_q) & ~halted;
wire   cen_e  = (cdiv == last) & ~halted;

generate if (SHORT == 1) assign halted = pause;
else begin : pause_timing
	reg stop = 0;
	always @(posedge clk) if (reset) stop <= 0; else if (frame_end) stop <= pause;
	assign halted = stop;
end endgenerate

// the processors start on a cycle of their own
reg cpu_reset = 1;
always @(posedge clk) if (reset) cpu_reset <= 1; else if (cdiv == last) cpu_reset <= 0;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h, v;
wire       hb, vb, hs, vs, line_end, snd_nmi;
generate if (SHORT == 1) begin : short_timing
	// MAME: 60 pictures with 2.5 ms of blanking, 960 sound interrupts a second
	reg [16:0] f = 0;
	reg [13:0] n = 0;
	always @(posedge clk) if (~halted) begin
		f <= frame_end ? 17'd0 : f + 1'd1;
		n <= (frame_end || n == 14'd6249) ? 14'd0 : n + 1'd1;
	end
	assign frame_end = (f == 17'd99999);
	assign vb = (f < 17'd15000), snd_nmi = (n < 14'd8);
	assign {h, v, hb, hs, vs, line_end} = 0;
end else begin : line_timing
	video_timing timing
	(
		.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end), .frame_end(frame_end),
		.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
	);
	assign snd_nmi = v[3];                          // every 16 lines, as on Burger Time
end endgenerate

////////////////////   MAIN   ////////////////////

wire [15:0] ma, sa;
wire  [7:0] md, sd;                                // what the processors write
wire        m_rnw, s_rnw;
wire        m_wr = cen_e & ~m_rnw;
wire        s_wr = cen_e & ~s_rnw;

reg         main_irq = 0, sub_irq = 0, main_run = 0;

wire m_cs_share = (ma[15:12] == 4'h0);
wire m_cs_spr   = (ma[15:9]  == 7'b0001000);
wire m_cs_fg    = (ma[15:10] == 6'b001000);
wire m_cs_attr  = (ma[15:10] == 6'b001001);
wire m_cs_reg   = (ma[15:1]  == 15'h1800);

wire [7:0] m_rom_q, m_share_q, m_spr_q, m_fg_q, m_attr_q;
reg  [7:0] m_din;
always @(posedge clk) if (cen_d)
	m_din <= ma[15] ? m_rom_q : m_cs_share ? m_share_q : m_cs_spr ? m_spr_q : m_cs_fg ? m_fg_q : m_cs_attr ? m_attr_q : 8'h00;

mc6809is main
(
	.clk(clk), .cen_E(cen_e), .cen_Q(cen_q), .D(m_din), .DOut(md), .ADDR(ma), .RnW(m_rnw),
	.BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(),
	.nIRQ(~(main_irq | (SHORT == 1 && s_wr && s_cs_reg && sa[2:0] == 3'd6))), .nFIRQ(1'b1), .nNMI(~vb), .nHALT(1'b1), .nRESET(~cpu_reset & main_run), .nDMABREQ(1'b1)
);

rom #(15) main_rom (.clk(clk), .we(rom_wr && rom_addr[18:15] == 4'd0), .waddr(rom_addr[14:0]), .din(rom_data), .addr(ma[14:0]), .dout(m_rom_q));

////////////////////   SUB   ////////////////////

wire s_cs_share = (sa[15:12] == 4'h0);
wire s_cs_map   = (sa[15:12] == 4'h1);
wire s_cs_mapt  = (sa[15:12] == 4'h2);             // the same memory with rows and columns exchanged
wire s_cs_reg   = (sa[15:3]  == 13'h0600);

wire  [7:0] s_rom_q, s_share_q, s_map_q;
wire [11:0] map_a = s_cs_mapt ? {sa[5:0], sa[11:6]} : sa[11:0];

reg [7:0] s_din;
always @(posedge clk) if (cen_d) begin
	s_din <= 8'h00;
	if (sa[15] | sa[14])          s_din <= s_rom_q;
	else if (s_cs_share)          s_din <= s_share_q;
	else if (s_cs_map | s_cs_mapt) s_din <= s_map_q;
	else if (s_cs_reg) case (sa[2:0])
		3'd0: s_din <= in_dsw;
		3'd1: s_din <= in_steer;
		3'd2: s_din <= in_p1;
		3'd3: s_din <= {vb, in_coin};
		default: ;
	endcase
end

mc6809is sub
(
	.clk(clk), .cen_E(cen_e), .cen_Q(cen_q), .D(s_din), .DOut(sd), .ADDR(sa), .RnW(s_rnw),
	.BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(),
	.nIRQ(~(sub_irq | (SHORT == 1 && m_wr && m_cs_reg && ma[0]))), .nFIRQ(1'b1), .nNMI(&in_coin[2:0]), .nHALT(1'b1), .nRESET(~cpu_reset), .nDMABREQ(1'b1)
);

wire [18:0] sub_w = rom_addr - 19'h04000;          // 08000-13FFF to 4000-FFFF
rom #(16) sub_rom (.clk(clk), .we(rom_wr && rom_addr >= 19'h08000 && rom_addr < 19'h14000), .waddr(sub_w[15:0]), .din(rom_data), .addr(sa), .dout(s_rom_q));

// Registers
reg  [9:0] scroll_x = 0, scroll_y = 0;
reg  [2:0] bg_color = 0, turn = 0;
reg  [7:0] slope = 0;
always @(posedge clk) begin
	if (s_wr & s_cs_reg) case (sa[2:0])
		3'd0: scroll_y[7:0] <= sd;
		3'd1: scroll_x[7:0] <= sd;
		3'd2: bg_color <= sd[2:0];                 // bit 0 also chooses the tiles
		3'd3: {scroll_x[9:8], scroll_y[9:8], main_run, turn} <= sd;
		3'd4: slope <= sd;
		3'd5: sub_irq <= 0;
		3'd6: main_irq <= 1;
		default: ;
	endcase
	if (m_wr & m_cs_reg) if (ma[0]) sub_irq <= 1; else main_irq <= 0;
	if (reset) begin {scroll_x, scroll_y, bg_color, turn, slope, main_run, main_irq, sub_irq} <= 0; end
end

ram2 #(12) share
(
	.clk(clk), .a_addr(ma[11:0]), .a_din(md), .a_we(m_wr & m_cs_share), .a_dout(m_share_q),
	.b_addr(sa[11:0]), .b_din(sd), .b_we(s_wr & s_cs_share), .b_dout(s_share_q)
);

////////////////////   PICTURE   ////////////////////

wire [8:0] c;
video video
(
	.clk(clk), .ce_pix(ce_pix), .x(h[7:0]), .y(v), .hblank(hb), .line_end(line_end), .flip(flip),
	.scroll_x(scroll_x), .scroll_y(scroll_y), .bg_color(bg_color), .turn(turn), .slope(slope),
	.ma(ma[9:0]), .md(md), .spr_we(m_wr & m_cs_spr), .fg_we(m_wr & m_cs_fg), .attr_we(m_wr & m_cs_attr),
	.spr_q(m_spr_q), .fg_q(m_fg_q), .attr_q(m_attr_q),
	.map_a(map_a), .sd(sd), .map_we(s_wr & (s_cs_map | s_cs_mapt)), .map_q(s_map_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .rgb(c)
);

// Three bits for each colour. The resistors are not known, the steps are MAME's.
function [7:0] level(input [2:0] b); level = {b, 1'b0, b, 1'b0}; endfunction

reg [2:0] hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	hb_d <= {hb_d[1:0], hb}; vb_d <= {vb_d[1:0], vb}; hs_d <= {hs_d[1:0], hs}; vs_d <= {vs_d[1:0], vs};
	{hblank, vblank, hsync, vsync} <= {hb_d[2], vb_d[2], hs_d[2], vs_d[2]};
	rgb <= {level(c[8:6]), level(c[5:3]), level(c[2:0])};
end

////////////////////   SOUND   ////////////////////

sound #(SHORT) sound
(
	.clk(clk), .reset(reset), .pause(halted), .nmi(snd_nmi),
	.latch_wr(s_wr & s_cs_reg & (sa[2:0] == 3'd7)), .latch_d(sd),
	.rom_wr(rom_wr && rom_addr[18:13] == 6'h0A), .rom_addr(rom_addr[12:0]), .rom_data(rom_data), .audio(audio)
);

endmodule
