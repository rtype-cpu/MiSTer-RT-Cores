//============================================================================
//  Gun Dealer (Dooyong, 1990): Z80 at 6 MHz, YM2203 at 1.5 MHz, 12 MHz crystal
//
//  ROM image: 00000 program (10000), 10000 background tiles (10000), 20000
//  foreground tiles (20000).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module gundealr_board #(parameter AS_MAME = 0, SHORT = 0)   // both only for the simulation
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input             second_board,   // the board of Yam! Yam!?: scroll and flip registers are different
	input             japan,          // input ports in another order
	input       [7:0] dsw0,           // c000
	input       [7:0] dsw1,           // c001
	input       [7:0] in_sys,         // c004
	input       [7:0] in_p2,          // c005
	input       [7:0] in_p1,          // c006

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output            ce_cpu,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// pixels and processor 6 MHz, sound 1.5 MHz
// (SHORT, for the simulation of the program without a picture: 2 clocks per pixel instead of 8)
reg [4:0] div = 0;
reg       stop = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = SHORT ? div[0] : (div[2:0] == 3'd7);
wire ce_p  = ce_pix & ~stop;
wire ce_n  = (SHORT ? ~div[0] : (div[2:0] == 3'd3)) & ~stop;
wire ce_ym = (SHORT ? (div[2:0] == 3'd7) : (div == 5'd31)) & ~stop;
assign ce_cpu = ce_p;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h, v;
wire       hb, vb, hs, vs, line_end, irq_timer, irq_frame;
video_timing #(AS_MAME) timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end),
	.irq_timer(irq_timer), .irq_frame(irq_frame), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Pause: the game stops at once, the picture goes on. It only starts again when the beam is at the place where
// it stopped, so no interrupt is lost or comes too early, and the game goes on as if nothing had happened.
reg [22:0] stop_at;
wire       there = (stop_at == {v, h, div});
always @(posedge clk) begin
	if (!stop) begin
		if (pause) begin stop <= 1; stop_at <= {v, h, div}; end
	end
	else if (!pause && there) stop <= 0;
	if (reset) stop <= 0;
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        iack   = ~m1_n & ~iorq_n;
wire  [7:0] prg_q, ram_q, pal_q, bg_q, fg_q, ym_q;

// Interrupt mode 0: the board puts the instruction on the bus
reg       irq = 0;
reg       irq_kind = 0;
always @(posedge clk) begin
	if (iack) irq <= 0;
	if (~stop & (irq_timer | irq_frame)) begin irq <= 1; irq_kind <= irq_frame; end
	if (reset) begin irq <= 0; irq_kind <= 0; end
end

reg [2:0] bank;
reg       flip;
reg [9:0] scroll_x, scroll_y;

wire cs_ram = (a[15:13] == 3'b111);
wire cs_fg  = (a[15:12] == 4'hD);
wire cs_bg  = (a[15:11] == 5'b11001);
wire cs_pal = (a[15:10] == 6'b110001);
wire cs_reg = (a[15:10] == 6'b110000);

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (iack)         din = irq_kind ? 8'hD7 : 8'hCF;     // RST 10, RST 08
	else if (~iorq_n) din = (a[7:1] == 7'd0) ? ym_q : 8'h00;
	else if (~&a[15:14]) din = prg_q;
	else if (cs_ram)  din = ram_q;
	else if (cs_fg)   din = fg_q;
	else if (cs_bg)   din = bg_q;
	else if (cs_pal)  din = pal_q;
	else case (a[9:0])
		10'h000: din = dsw0;
		10'h001: din = dsw1;
		10'h004: din = japan ? in_p1  : in_sys;
		10'h005: din = in_p2;
		10'h006: din = japan ? in_sys : in_p1;
		default: ;
	endcase
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(16) prg (.clk(clk), .we(rom_wr && rom_addr[17:16] == 2'd0), .waddr(rom_addr[15:0]), .din(rom_data),
	.addr({a[15] ? bank[1:0] : {1'b0, a[14]}, a[13:0]}), .dout(prg_q));
rom #(13) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[12:0]), .din(dout), .addr(a[12:0]), .dout(ram_q));

always @(posedge clk) begin
	if (mem_wr & cs_reg) begin
		if (a[9:0] == 10'h014) flip <= second_board ? dout[7] : dout[0];
		if (a[9:0] == 10'h016) bank <= dout[2:0];
		if (second_board) case (a[9:0])
			10'h010: scroll_x[7:0] <= dout;
			10'h011: scroll_x[9:8] <= dout[1:0];
			10'h012: scroll_y[7:0] <= dout;
			10'h013: scroll_y[9:8] <= dout[1:0];
			default: ;
		endcase
		else case (a[9:0])
			10'h020: scroll_x[9:8] <= dout[1:0];
			10'h021: scroll_x[7:0] <= dout;
			10'h022: scroll_y[9:8] <= dout[1:0];
			10'h023: scroll_y[7:0] <= dout;
			default: ;
		endcase
	end
	if (reset) begin bank <= 0; flip <= 0; scroll_x <= 0; scroll_y <= 0; end
end

////////////////////   PICTURE   ////////////////////

wire [14:0] c;
wire  [8:0] x = h - 9'd92;
video video
(
	.clk(clk), .ce_pix(ce_pix), .x(x[7:0]), .y(v[7:0]), .flip(flip), .scroll_x(scroll_x), .scroll_y(scroll_y[8:0]),
	.a(a[11:0]), .din(dout), .pal_we(mem_wr & cs_pal), .bg_we(mem_wr & cs_bg), .fg_we(mem_wr & cs_fg),
	.pal_q(pal_q), .bg_q(bg_q), .fg_q(fg_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .rgb(c)
);

reg [1:0] hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	hb_d <= {hb_d[0], hb}; vb_d <= {vb_d[0], vb}; hs_d <= {hs_d[0], hs}; vs_d <= {vs_d[0], vs};
	{hblank, vblank, hsync, vsync} <= {hb_d[1], vb_d[1], hs_d[1], vs_d[1]};
	rgb <= {c[14:10], c[14:12], c[9:5], c[9:7], c[4:0], c[4:2]};
end

////////////////////   SOUND   ////////////////////

reg [7:0] ym_din;
reg       ym_a, ym_cs_n = 1, ym_wr_n = 1;
always @(posedge clk) begin
	ym_din  <= dout;
	ym_a    <= a[0];
	ym_cs_n <= iorq_n | ~m1_n | (a[7:1] != 7'd0);
	ym_wr_n <= wr_n;
end

wire signed [15:0] fm;
wire         [7:0] psg_a, psg_b, psg_c;
jt03 ym2203
(
	.rst(reset), .clk(clk), .cen(ce_ym), .din(ym_din), .addr(ym_a), .cs_n(ym_cs_n), .wr_n(ym_wr_n),
	.dout(ym_q), .irq_n(), .IOA_in(8'hff), .IOB_in(8'hff), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(psg_a), .psg_B(psg_b), .psg_C(psg_c), .fm_snd(fm), .psg_snd(), .snd(), .snd_sample(), .debug_view()
);

// FM and SSG against each other as in MAME, no schematic of this board is known. At 3/4 the loudest
// moments (a coin during music) still fit.
// The game plays noise with period 0, that is the fastest noise, and a tone with period 0 is one of 94 kHz.
// Nobody hears that tone, but it would come back as a whistle when the sound is sampled at 48 kHz. So the SSG
// is the average of the last 32 clocks of the chip: 47 kHz and its multiples are gone, 10 kHz loses 0.7 dB.
wire         [9:0] psg = psg_a + psg_b + psg_c;
reg          [9:0] psg_last[32];
reg          [4:0] psg_n = 0;
reg         [14:0] psg_sum = 0;                      // 32 times the average
initial for (int i = 0; i < 32; i++) psg_last[i] = 0;
always @(posedge clk) if (ce_ym) begin
	psg_n           <= psg_n + 1'd1;
	psg_last[psg_n] <= psg;
	psg_sum         <= psg_sum + psg - psg_last[psg_n];
end
wire signed [17:0] sum = fm + $signed({2'b0, psg_sum, 1'b0});
wire signed [17:0] mix = sum - (sum >>> 2);
always @(posedge clk) audio <= stop ? 16'sd0 : (mix > 18'sd32767) ? 16'sd32767 : (mix < -18'sd32768) ? -16'sd32768 : mix[15:0];

endmodule
