//============================================================================
//  Fail Gate (Success / Seibu, 1991)
//
//  ROM image: 00000 background map, 40000 background tiles, 80000 foreground
//  tiles, C0000 foreground map (all these go to the SDRAM), D0000 sprites,
//  F0000 program (18000), 108000 sound program (8000), 110000 scrambled sound
//  program (2000), 112000 text (2000), 114000 PROMs: text, background,
//  foreground, sprites (100 each).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module failgate
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,
	output reg        held = 0,    // the game stands still

	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1, in_p2, in_sys, dsw2, dsw1,     // c000-c004
	input       [7:0] in_coin,                              // 4013 of the sound processor

	input             flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            rd,
	output     [18:0] rd_addr,
	input             rd_ack,
	input      [31:0] rd_q,
	input             rd_ok,

	output            ce_pix,
	output     [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

// 48 MHz / 8 = 6 MHz for the pixels and the processor
reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 3'd7);
wire   ce_p   = (div == 3'd7) & ~held;
wire   ce_n   = (div == 3'd3) & ~held;

wire [8:0] h;
wire [7:0] v;
wire       line_end, pre_end, hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end), .pre_end(pre_end),
	.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// The game stops and goes on only at the end of line 238, just before the
// interrupt, so it stands still for whole pictures and nothing in it changes.
always @(posedge clk) begin
	if (line_end && v == 8'd238) held <= pause;
	if (reset) held <= 0;
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg   [7:0] din;
reg         irq = 0, vec = 0;

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

reg  wr_old = 0;
wire mem_wr = ~mreq_n & ~wr_n;
wire wr     = mem_wr & ~wr_old;    // one clock
always @(posedge clk) wr_old <= mem_wr;
wire inta   = ~iorq_n & ~m1_n;

// RST 10 at the start of the blanking, RST 08 at line 0. T80 looks at the
// interrupt pin some clocks before the end of an instruction, so it comes early.
always @(posedge clk) begin
	if (inta) irq <= 0;
	if (pre_end & ~held) begin
		if (v == 8'd239) begin irq <= 1; vec <= 1; end
		if (v == 8'd255) begin irq <= 1; vec <= 0; end
	end
	if (reset) begin irq <= 0; vec <= 0; end
end

wire cs_txt = (a[15:11] == 5'b11010);
wire cs_pal = (a[15:8] == 8'hD8);
wire cs_ext = (a[15:8] == 8'hDA);
wire cs_reg = (a[15:4] == 12'hDC0);
wire cs_snd = (a[15:4] == 12'hDE0);
wire cs_obj = (a[15:9] == 7'h7F);
wire cs_ram = (a[15:13] == 3'b111) & ~cs_obj;

reg  [7:0] ctrl = 8'h09;           // dc11
always @(posedge clk) begin
	if (wr && a == 16'hDC11) ctrl <= dout;
	if (reset) ctrl <= 8'h09;
end

wire [7:0]  prg_q, ram_q, txt_q, pal_q, ext_q, obj_q, snd_q;
wire [16:0] prg_a = a[15] ? {({1'b0, ctrl[5:4]} + 3'd2), a[13:0]} : {2'b00, a[14:0]};
wire        prg_wr = rom_wr && (rom_addr[20:16] == 5'h0F || rom_addr[20:15] == 6'b1_0000_0);
sdpram #(17, 8, 'h18000) prg (.clk(clk), .we(prg_wr), .waddr({rom_addr[20], rom_addr[15:0]}), .d(rom_data), .raddr(prg_a), .q(prg_q));
dpram  #(13) ram (.clk(clk), .we_a(mem_wr & cs_ram), .addr_a(a[12:0]), .d_a(dout), .q_a(ram_q), .addr_b(13'd0), .q_b());

always @* begin
	din = 8'h00;
	if (inta)                     din = vec ? 8'hD7 : 8'hCF;
	else if (a[15:14] != 2'b11)   din = prg_q;
	else if (cs_ram)              din = ram_q;
	else if (cs_obj)              din = obj_q;
	else if (cs_txt)              din = txt_q;
	else if (cs_pal)              din = pal_q;
	else if (cs_ext)              din = ext_q;
	else if (cs_snd)              din = snd_q;
	else case (a)
		16'hC000: din = in_p1;
		16'hC001: din = in_p2;
		16'hC002: din = in_sys;
		16'hC003: din = dsw2;
		16'hC004: din = dsw1;
		default: ;
	endcase
end

////////////////////   PICTURE AND SOUND   ////////////////////

wire [11:0] grb;
video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .line_end(line_end), .flip(flip),
	.a(a), .din(dout), .txt_we(mem_wr & cs_txt), .pal_we(mem_wr & cs_pal), .ext_we(mem_wr & cs_ext), .obj_we(mem_wr & cs_obj), .reg_we(wr & cs_reg),
	.obj_copy(wr && a == 16'hDC19), .ctrl(ctrl), .txt_q(txt_q), .pal_q(pal_q), .ext_q(ext_q), .obj_q(obj_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.rd(rd), .rd_addr(rd_addr), .rd_ack(rd_ack), .rd_q(rd_q), .rd_ok(rd_ok), .rgb(grb)
);
assign rgb = {grb[7:4], grb[7:4], grb[11:8], grb[11:8], grb[3:0], grb[3:0]};
always @(posedge clk) if (ce_pix) {hblank, vblank, hsync, vsync} <= {hb, vb, hs, vs};

sound sound
(
	.clk(clk), .reset(reset), .pause(held), .main_a(a[3:0]), .main_din(dout), .main_wr(wr & cs_snd), .main_q(snd_q), .in_coin(in_coin),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .audio(audio)
);

endmodule
