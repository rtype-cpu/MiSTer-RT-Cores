//============================================================================
//  Disco Boy / DJ Girl (Soft Art, 1993)
//
//  ROM image: 000000 program (30000), 030000 sound program and samples (20000),
//  050000 sprites (a0000), 0f0000 tiles (40000), 130000 more tiles (100000).
//  From 050000 on it goes to the SDRAM.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module discoboy_board #(parameter PD = 6, parameter [9:0] HT = 10'd512, parameter [8:0] VT = 9'd264, parameter [9:0] INT_EARLY = 10'd4, parameter MAME = 0)
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,
	input             locked,      // the clock is steady: the SDRAM may start

	input             loading,
	input             rom_wr,
	input      [21:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input       [7:0] dsw1,        // port 00
	input       [7:0] in_sys,      // port 01
	input       [7:0] in_p1,       // port 02
	input       [7:0] in_p2,       // port 03
	input       [7:0] dsw2,        // port 04
	input             flip,
	input             fm_high,

	input      [3:0]  h_adj,
	input      [3:0]  v_adj,
	input      [1:0]  shorten,     // picture shown in 15/16 (1) or 7/8 (2, 3) of the time

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output     [15:0] audio,

	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	inout      [15:0] SDRAM_DQ,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

////////////////////   CLOCKS   ////////////////////

// Processor 6 MHz, pixels 48 MHz / PD
reg [2:0] div = 0, pdiv = 0;
always @(posedge clk) begin
	div  <= div + 1'd1;
	pdiv <= ce_dot ? 3'd0 : pdiv + 1'd1;
end
wire ce_dot = (pdiv == PD - 1);
wire ce_p = (div == 3'd7) & ~pause;
wire ce_n = (div == 3'd3) & ~pause;

////////////////////   VIDEO TIMING   ////////////////////

wire [9:0] h;
wire [8:0] v;
wire [9:0] x;
wire       hb, vb, hs, vs, line_end;

// Changes in the menu are taken over between two lines in the middle of the
// picture, far from both syncs, so that no pulse is cut.
reg  [3:0] h_now = 0, v_now = 0;
reg  [1:0] mode = 0;
always @(posedge clk) if (line_end && v == 9'd100) begin h_now <= h_adj; v_now <= v_adj; mode <= shorten; end

video_timing #(HT, VT) timing
(
	.clk(clk), .ce_pix(ce_dot), .h_adj(h_now), .v_adj(v_now),
	.h(h), .v(v), .line_end(line_end), .vblank(vb), .hsync(hs), .vsync(vs)
);
shorter shorter (.clk(clk), .ce(ce_dot), .h(h), .mode(mode), .ce_pix(ce_pix), .x(x), .hblank(hb));

// Interrupt at the end of the picture. T80 looks at the pin some clocks before
// the end of an instruction, so it comes a bit early.
wire vbl_tick = line_end && (v == 9'd247);
wire irq_tick = ce_dot && (h == HT - 10'd1 - INT_EARLY) && (v == 9'd247);

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, pal_q, att_q, tile_q, obj_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_wr  = ~iorq_n & ~wr_n;

// 00: 0 sprite list in place of the tiles at d000   01: 2-0 ROM, 5-4 sprite pictures, 7-6 tile pictures
// 03: sound command   07: 5 second half of the colours. The use of 06 and the other bits of 07 is not known
reg         obj_sel = 0, pal_bank = 0;
reg   [7:0] bank = 0;

wire cs_pal  = (a[15:11] == 5'b11000);
wire cs_att  = (a[15:11] == 5'b11001);
wire cs_vid  = (a[15:12] == 4'hD);
wire cs_ram  = (a[15:13] == 3'b111);

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~iorq_n) begin
		if (~m1_n) din = 8'hFF;
		else case (a[7:0])
			8'h00: din = dsw1;
			8'h01: din = in_sys;
			8'h02: din = in_p1;
			8'h03: din = in_p2;
			8'h04: din = dsw2;
			default: ;
		endcase
	end
	else if (~a[15] | ~a[14]) din = prg_q;
	else if (cs_pal) din = pal_q;
	else if (cs_att) din = att_q;
	else if (cs_vid) din = obj_sel ? obj_q : tile_q;
	else             din = ram_q;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

wire [17:0] prg_a = a[15] ? {1'b0, bank[2:0], a[13:0]} + 18'h10000 : {3'd0, a[14:0]};
rom #(18, 8, 196608) prg (.clk(clk), .we(rom_wr && rom_addr[21:18] == 0 && rom_addr[17:16] != 2'b11), .waddr(rom_addr[17:0]), .din(rom_data), .addr(prg_a), .dout(prg_q));
rom #(13) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[12:0]), .din(dout), .addr(a[12:0]), .dout(ram_q));

reg io_wr_d = 0;
always @(posedge clk) begin
	io_wr_d <= io_wr;
	if (irq_tick & ~pause) irq <= 1;
	if (~iorq_n & ~m1_n) irq <= 0;
	if (io_wr) case (a[7:0])
		8'h00: obj_sel  <= dout[0];
		8'h01: bank     <= dout;
		8'h07: pal_bank <= dout[5];
		default: ;
	endcase
	if (reset) begin irq <= 0; obj_sel <= 0; bank <= 0; pal_bank <= 0; end
end
wire snd_wr = io_wr & ~io_wr_d & (a[7:0] == 8'h03);

////////////////////   PICTURES IN THE SDRAM   ////////////////////

// Sprites: the two halves of a row are 32 bytes (of each ROM) apart. The
// address bits are changed so that a row is in one piece.
wire        pic = (rom_addr >= 22'h050000);
wire [21:0] la  = rom_addr - 22'h050000;
wire        obj = (rom_addr < 22'h0F0000);
reg         w_on = 0;
reg  [20:0] w_a;
reg   [7:0] w_d;
wire  [2:0] phase;
wire        v_rd, v_ref, ready, q_ok;
wire [20:0] v_a;
wire [63:0] q;
assign rom_wait = w_on | (rom_wr & pic) | ~ready;

// While the ROMs come in, the memory refreshes itself in the free slots. If they
// come so fast that there are none, a refresh goes before the write: one in 41
// slots of 1/6 us, 9300 in 64 ms (8192 are needed).
reg   [5:0] since = 0;
wire        ref_due = loading && since[5] && since[3];
wire        w_go = w_on & ~ref_due;
always @(posedge clk) begin
	if (phase == 7) since <= (!loading || !w_go) ? 6'd0 : since + 1'd1;
	if (phase == 7 && w_go && ready) w_on <= 0;
	if (rom_wr && pic) begin
		w_on <= 1; w_d <= rom_data;
		w_a  <= obj ? {la[20:7], la[5:2], la[6], la[1:0]} : la[20:0];
	end
end

sdram sdram
(
	.clk(clk), .locked(locked), .phase(phase), .ready(ready),
	.rd(v_rd & ~loading & ~w_on), .wr(w_go), .refresh(v_ref | loading), .addr(w_on ? w_a : v_a), .din(w_d), .q(q), .q_ok(q_ok),
	.SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQ(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH), .SDRAM_nCS(SDRAM_nCS),
	.SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

////////////////////   VIDEO   ////////////////////

wire [11:0] c;
wire        late;
video #(VT, MAME) video
(
	.clk(clk), .ce_pix(ce_pix), .h(x), .v(v), .line_end(line_end), .snap(vbl_tick), .flip(flip), .bank(bank[7:4]),
	.a(a[11:0]), .din(dout), .pal_bank(pal_bank),
	.pal_we(mem_wr & cs_pal), .att_we(mem_wr & cs_att), .tile_we(mem_wr & cs_vid & ~obj_sel), .obj_we(mem_wr & cs_vid & obj_sel),
	.pal_q(pal_q), .att_q(att_q), .tile_q(tile_q), .obj_q(obj_q),
	.phase(phase), .rd(v_rd), .refresh(v_ref), .addr(v_a), .q(q), .q_ok(q_ok),
	.rgb(c), .late(late)
);

reg hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	{hb_d, vb_d, hs_d, vs_d} <= {hb, vb, hs, vs};
	{hblank, vblank, hsync, vsync} <= {hb_d, vb_d, hs_d, vs_d};
	rgb <= {{2{c[11:8]}}, {2{c[7:4]}}, {2{c[3:0]}}};
end

////////////////////   SOUND   ////////////////////

sound sound
(
	.clk(clk), .reset(reset), .pause(pause), .fm_high(fm_high), .latch_wr(snd_wr), .latch_d(dout),
	.rom_wr(rom_wr && (rom_addr[21:16] == 6'h03 || rom_addr[21:16] == 6'h04)), .rom_addr({rom_addr[16] ^ 1'b1, rom_addr[15:0]}), .rom_data(rom_data), .audio(audio)
);

endmodule
