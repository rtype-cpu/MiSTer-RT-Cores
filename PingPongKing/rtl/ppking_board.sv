//============================================================================
//  Ping-Pong King (Taito, 1985), board M6100094A
//
//  Z80 at 6 MHz, Z80 at 3 MHz for the sound and the controls, 6809 at 750 kHz
//  for the speech, YM2203 at 1.5 MHz, MSM5205. One 12 MHz crystal.
//
//  ROM image: 00000 main (C000), 0C000 second Z80 (4000), 10000 speech (4000),
//  14000 text (2000), 16000 background (6000), 1C000 sprites (A000).
//
//  Main CPU                                 Second CPU
//    0000-BFFF ROM                            0000-7FFF ROM
//    C000-CBFF sprites, work memory           8000-83FF RAM
//    CC00-CC0F scroll of the background       I/O 00-01 YM2203
//    CE00      scroll of the text                 20-21 link to the main CPU
//    CF00      bank of the text                   40    ends the interrupt
//    D000-D7FF palette                            80-81 controls and coins
//    D800-E7FF background                         A0-A7 sound switches
//    E800-EFFF text                               E0    command for the 6809
//    F000-F7FF RAM with a battery
//    I/O C000-C007 latch: 0 sprite buffer, 3 NMI enable, 4 reset of the second
//        CPU, 7 flip; C09E-C09F link; C0C0-C0C1 serial chip to a second cabinet
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ppking_board #(parameter AS_MAME = 0, SHORT = 0)   // both only for the simulation
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [4:0] sw1, sw2,    // 0 = switch on
	input       [7:0] sw3,         // 1 = switch on
	input       [5:0] in_sys, in_p1, in_p2,
	input             coin_a, coin_b,
	input             filter,      // sound filters of the sister board

	input             nv_wr,       // saved memory F000-F3FF, only during a reset or pause
	input       [9:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,
	output reg        nv_change = 0,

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

// SHORT, for the simulation of the programs without a picture: 2 clocks per pixel instead of 8.
// The dividers of the slower chips count half pixels (12 MHz).
wire      irq_main;
reg [1:0] sub8 = 0;
reg [3:0] div = 0;
wire      half = SHORT ? 1'b1 : (sub8 == 2'd3);
always @(posedge clk) begin sub8 <= sub8 + 1'd1; if (half) div <= div + 1'd1; end
assign ce_pix = half & div[0];
// A pause starts and ends at the start of a blanking, so it takes whole pictures out
// and the game goes on exactly as without it.
reg       hold = 0;
always @(posedge clk) begin if (irq_main) hold <= pause; if (reset) hold <= 0; end
wire run    = ~hold;
wire ce_p   = half &  div[0] & run;
wire ce_n   = half & ~div[0] & run;
wire ce2_p  = half & (div[1:0] == 2'd3) & run;
wire ce2_n  = half & (div[1:0] == 2'd1) & run;
wire ce_ym  = half & (div[2:0] == 3'd7) & run;
wire ce_e   = half & (div == 4'd15) & run;
wire ce_q   = half & (div == 4'd11) & run;
assign ce_cpu = ce_p;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h;
wire [7:0] v;
wire       hb, vb, hs, vs, line_end, irq_sub;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end),
	.irq_main(irq_main), .irq_sub(irq_sub), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

////////////////////   MAIN PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, nvr_q, lnk_q;
wire  [7:0] spr_q0, spr_q1, spr_q2, pal_q0, pal_q1, vid_q, col_q, txt_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_rd  = ~iorq_n & ~rd_n & m1_n;
wire        io_wr  = ~iorq_n & ~wr_n;
wire        cs_lat = (a[7:3] == 5'b00000);
wire        cs_lnk = (a[7:5] == 3'b100);

reg irq = 0;
always @(posedge clk) begin
	if (~m1_n & ~iorq_n) irq <= 0;
	if (irq_main & run)  irq <= 1;
	if (reset) irq <= 0;
end

reg [7:0] lat = 0;                       // LS259
reg       iord_old = 0, iowr_old = 0;
wire      lnk_rd = iord_old & ~io_rd;    // at the end of a read
wire      io_wr1 = io_wr & ~iowr_old;    // at the start of a write
always @(posedge clk) begin
	iord_old <= io_rd; iowr_old <= io_wr;
	if (io_wr & cs_lat) lat[a[2:0]] <= dout[0];
	if (reset) lat <= 0;
end
wire flip = lat[7];

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~m1_n & ~iorq_n)  din = 8'hFF;
	else if (~iorq_n)     din = cs_lnk ? lnk_q : (a[7:5] == 3'b110) ? {7'd0, a[0]} : 8'h00;   // serial chip: ready to send, nothing came
	else casez (a[15:10])
		6'b0?????, 6'b10????: din = prg_q;
		6'b110000: din = spr_q0;
		6'b110001: din = spr_q1;
		6'b110010: din = spr_q2;
		6'b110100: din = pal_q0;
		6'b110101: din = pal_q1;
		6'b11011?: din = vid_q;
		6'b11100?: din = col_q;
		6'b11101?: din = txt_q;
		6'b11110?: din = nvr_q;
		default:   din = 8'h00;
	endcase
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(16) prg (.clk(clk), .we(rom_wr && rom_addr[17:16] == 2'd0 && ~&rom_addr[15:14]), .waddr(rom_addr[15:0]), .din(rom_data), .addr(a), .dout(prg_q));
wire nvr_we = mem_wr & (a[15:11] == 5'b11110);
dpram #(11) nvr (.clk(clk), .a_addr(nv_wr ? {1'b0, nv_addr} : a[10:0]), .a_din(nv_wr ? nv_din : dout), .a_we(nv_wr | nvr_we), .a_dout(nvr_q),
	.b_addr({1'b0, nv_addr}), .b_dout(nv_dout));
always @(posedge clk) nv_change <= nvr_we & ~a[10] & (nvr_q != dout);

////////////////////   PICTURE   ////////////////////

wire [14:0] c;
wire  [8:0] x = h - 9'd92;
video #(AS_MAME) video
(
	.clk(clk), .ce_pix(ce_pix), .line_end(line_end), .act(~hb), .x(x[7:0]), .y(v), .flip(flip), .spr_buf(lat[0]),
	.a(a[11:0]), .din(dout),
	.spr_we({3{mem_wr & (a[15:12] == 4'hC)}} & {a[11:10] == 2'd2, a[11:10] == 2'd1, a[11:10] == 2'd0}),
	.scr_we(mem_wr & (a[15:8] == 8'hCC)), .fgs_we(mem_wr & (a[15:8] == 8'hCE)), .att_we(mem_wr & (a[15:8] == 8'hCF)),
	.pal_we({2{mem_wr & (a[15:11] == 5'b11010)}} & {a[10], ~a[10]}),
	.vid_we(mem_wr & (a[15:11] == 5'b11011)), .col_we(mem_wr & (a[15:11] == 5'b11100)), .txt_we(mem_wr & (a[15:11] == 5'b11101)),
	.spr_q0(spr_q0), .spr_q1(spr_q1), .spr_q2(spr_q2), .pal_q0(pal_q0), .pal_q1(pal_q1), .vid_q(vid_q), .col_q(col_q), .txt_q(txt_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .rgb(c)
);

reg [2:0] hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	hb_d <= {hb_d[1:0], hb}; vb_d <= {vb_d[1:0], vb}; hs_d <= {hs_d[1:0], hs}; vs_d <= {vs_d[1:0], vs};
	{hblank, vblank, hsync, vsync} <= {hb_d[2], vb_d[2], hs_d[2], vs_d[2]};
	rgb <= {c[14:10], c[14:12], c[9:5], c[9:7], c[4:0], c[4:2]};
end

////////////////////   LINK, CONTROLS   ////////////////////

wire [15:0] sa;
wire  [7:0] sdout, slnk_q, ctl_q;
wire        sm1_n, smreq_n, siorq_n, srd_n, swr_n;
wire        s_iowr = ~siorq_n & ~swr_n;
wire        s_iord = ~siorq_n & ~srd_n & sm1_n;
reg         s_iowr_old = 0, s_iord_old = 0;
always @(posedge clk) begin s_iowr_old <= s_iowr; s_iord_old <= s_iord; end
wire        s_wr1 = s_iowr & ~s_iowr_old;
wire        s_rd1 = s_iord_old & ~s_iord;
reg         srst = 1;                    // latch 4 resets the second CPU, its sound chip and the link
always @(posedge clk) srst <= reset | lat[4];
wire  [7:0] ioa;
wire        lockout = ioa[0];

link8741 link
(
	.clk(clk), .reset(srst), .sw1(sw1), .sw2(sw2),
	.m_wr(io_wr1 & cs_lnk), .m_rd(lnk_rd & cs_lnk), .m_a(a[0]), .m_din(dout), .m_dout(lnk_q),
	.s_wr(s_wr1 & (sa[7:5] == 3'd1)), .s_a(sa[0]), .s_din(sdout), .s_dout(slnk_q),
	.c_wr(s_wr1 & (sa[7:5] == 3'd4)), .c_rd(s_rd1 & (sa[7:5] == 3'd4)), .c_a(sa[0]), .c_din(sdout), .c_dout(ctl_q),
	.in_sys(in_sys), .in_p1(in_p1), .in_p2(in_p2), .coin_a(coin_a), .coin_b(coin_b), .lockout(lockout)
);

////////////////////   SECOND PROCESSOR   ////////////////////

reg sirq = 0;
always @(posedge clk) begin
	if (irq_sub & run) sirq <= 1;
	if (~siorq_n & sm1_n & (sa[7:5] == 3'd2)) sirq <= 0;
	if (srst) sirq <= 0;
end

wire [7:0] sprg_q, sram_q, ym_q;
reg  [7:0] sdin;
always @* begin
	sdin = 8'hFF;
	if (~siorq_n) case (sa[7:5])
		3'd0: sdin = sm1_n ? ym_q : 8'hFF;
		3'd1: sdin = sm1_n ? slnk_q : 8'hFF;
		3'd4: sdin = sm1_n ? ctl_q : 8'hFF;
		default: ;
	endcase
	else if (~sa[15])         sdin = sprg_q;
	else if (~sa[14])         sdin = sram_q;
end

wire ym_irq_n;
T80pa subcpu
(
	.RESET_n(~srst), .CLK(clk), .CEN_p(ce2_p), .CEN_n(ce2_n),
	.WAIT_n(1'b1), .INT_n(~sirq), .NMI_n(ym_irq_n), .BUSRQ_n(1'b1),
	.M1_n(sm1_n), .MREQ_n(smreq_n), .IORQ_n(siorq_n), .RD_n(srd_n), .WR_n(swr_n),
	.A(sa), .DI(sdin), .DO(sdout)
);
rom #(14) sprg (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h3), .waddr(rom_addr[13:0]), .din(rom_data), .addr({sa[14], sa[12:0]}), .dout(sprg_q));
rom #(10) sram (.clk(clk), .we(~smreq_n & ~swr_n & (sa[15:14] == 2'b10)), .waddr(sa[9:0]), .din(sdout), .addr(sa[9:0]), .dout(sram_q));

////////////////////   SOUND CHIP   ////////////////////

reg [7:0] ym_din;
reg       ym_a, ym_cs_n = 1, ym_wr_n = 1;
always @(posedge clk) begin
	ym_din  <= sdout;
	ym_a    <= sa[0];
	ym_cs_n <= siorq_n | ~sm1_n | (sa[7:5] != 3'd0);
	ym_wr_n <= swr_n;
end

wire signed [15:0] fm;
wire         [7:0] psg_a, psg_b, psg_c;
jt03 ym2203
(
	.rst(srst), .clk(clk), .cen(ce_ym), .din(ym_din), .addr(ym_a), .cs_n(ym_cs_n), .wr_n(ym_wr_n),
	.dout(ym_q), .irq_n(ym_irq_n), .IOA_in(ioa), .IOB_in(~sw3), .IOA_out(ioa), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(psg_a), .psg_B(psg_b), .psg_C(psg_c), .fm_snd(fm), .psg_snd(), .snd(), .snd_sample(), .debug_view()
);

////////////////////   SPEECH   ////////////////////

wire s_cmd = s_wr1 & (sa[7:5] == 3'd7);
reg  [7:0] cmd = 0;
reg        cmd_new = 0, nmi_n = 1;
wire [15:0] pa;
wire  [7:0] pdout, pprg_q;
wire        prnw;
reg   [7:0] pdin;
always @(posedge clk) begin
	if (ce_e & prnw & (pa[15:12] == 4'h2)) cmd_new <= 0;
	if (s_cmd) begin cmd <= sdout; cmd_new <= 1; end
	if (ce_e) nmi_n <= ~cmd_new;
	if (half & (div == 4'd14)) pdin <= pa[15] ? pprg_q : (pa[15:12] == 4'h2) ? cmd : 8'h00;
	if (reset) begin cmd <= 0; cmd_new <= 0; nmi_n <= 1; end
end
rom #(14) pprg (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h4), .waddr(rom_addr[13:0]), .din(rom_data), .addr({pa[14], pa[12:0]}), .dout(pprg_q));

reg [2:0] prst = 0;
always @(posedge clk) if (reset) prst <= 0; else if (ce_e & ~&prst) prst <= prst + 1'd1;
mc6809is cpu3
(
	.clk(clk), .cen_E(ce_e), .cen_Q(ce_q), .D(pdin), .DOut(pdout), .ADDR(pa), .RnW(prnw),
	.BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(), .nIRQ(1'b1), .nFIRQ(1'b1), .nNMI(nmi_n),
	.nHALT(1'b1), .nRESET(&prst), .nDMABREQ(1'b1)
);

// bits 3-0 data, 4 clock, 5 reset of the MSM5205. It takes the data 6 of its own clocks (455 kHz) after the clock falls.
reg  [5:0] adp = 0;
reg  [9:0] wait6 = 0;
wire       adp_wr = ce_e & ~prnw & (pa[15:12] == 4'h1);
localparam [9:0] DELAY = SHORT ? 10'd158 : 10'd633;
always @(posedge clk) begin
	if (run & (wait6 != 0)) wait6 <= wait6 - 1'd1;
	if (adp_wr) begin adp <= pdout[5:0]; if (adp[4] & ~pdout[4]) wait6 <= DELAY; end
	if (reset) begin adp <= 0; wait6 <= 0; end
end
wire signed [11:0] voice;
msm5205 msm (.clk(clk), .sample(run & (wait6 == 10'd1)), .hold_in(adp[5]), .din(adp[3:0]), .out(voice));

////////////////////   MIX   ////////////////////

// Ports A0-A7 are the latch 9R of the sound section, its data is bit 1 of the
// sound chip's port A. Switches 4-7 set the level of the speech (220k, 100k, 47k
// and 22k next to a fixed 220k), as on the schematic of the sister board.
reg [7:0] fc = 0;
always @(posedge clk) begin
	if (s_wr1 & (sa[7:5] == 3'd5)) fc[sa[2:0]] <= ioa[1];
	if (srst) fc <= 0;
end
reg [8:0] gain;                          // 256 with 4, 6 and 7 on, the normal setting
always @(posedge clk) gain <= AS_MAME ? 9'd256 : 9'd15 + (fc[4] ? 9'd15 : 9'd0) + (fc[5] ? 9'd34 : 9'd0) + (fc[6] ? 9'd72 : 9'd0) + (fc[7] ? 9'd154 : 9'd0);

wire signed [16:0] speech;
mixer mixer (.clk(clk), .ce(ce_ym), .filter(filter), .gain(gain), .voice(voice), .out(speech));

// Levels fitted to the sound of MAME: 1/2, 42 and 19/32
wire signed [21:0] speech19 = speech * 22'sd19;
wire         [9:0] psg = psg_a + psg_b + psg_c;
wire        [15:0] psg42 = psg * 6'd42;
wire signed [18:0] mix = 19'(fm >>> 1) + $signed({3'b0, psg42}) + 19'(speech19 >>> 5);
always @(posedge clk) audio <= hold ? 16'sd0 : (mix > 19'sd32767) ? 16'sd32767 : (mix < -19'sd32768) ? -16'sd32768 : mix[15:0];

endmodule

// Level of the speech and, if wanted, the two low passes that the schematic of
// the sister board shows: 100k with 470p (3.4 kHz), 47k and 68k with 22n (260 Hz).
module mixer
(
	input                     clk,
	input                     ce,        // 1.5 MHz
	input                     filter,
	input               [8:0] gain,
	input signed       [11:0] voice,
	output reg signed  [16:0] out
);
reg signed [20:0] v = 0;
reg signed [31:0] f1 = 0, f2 = 0;
always @(posedge clk) begin
	v <= voice * $signed({1'b0, gain});                              // 12 bits and 8 bits behind the point
	if (ce) begin
		f1 <= f1 + ((32'(v) <<< 10) - f1) / 128 * 2;                 // 1 / 64 to the nearest easy number: 3.7 kHz
		f2 <= f2 + ((f1 - f2) >>> 10);                               // 230 Hz
	end
	out <= filter ? 17'(f2 >>> 13) : 17'(v >>> 5);                   // the filtered one is softer, so it gets a bit more
end
endmodule
