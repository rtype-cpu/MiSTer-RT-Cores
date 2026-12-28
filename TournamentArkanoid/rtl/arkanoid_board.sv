//============================================================================
//  Taito Arkanoid board (J1100075A, K1100181A): everything but the controls
//
//  12 MHz crystal. Z80 6 MHz, YM2149 3 MHz with pin 26 low, MC68705P5 3 MHz.
//  From the board's schematics:
//   - The interrupt of the Z80 comes at the end of the vertical blanking.
//   - An access to the picture memory waits while the 3 MHz clock is high, one
//     to the sound chip takes one wait.
//   - One 8 bit up/down counter serves the dials of both players, bit 2 of D008
//     selects the dial that turns it.
//   - Bit 4 of D008 is address line 14 of the second program ROM.
//   - The watchdog counts 128 pictures.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module arkanoid_board #(parameter AS_MAME = 0, SHORT = 0)    // simulation: MAME's interrupt and no waits; 2 clocks a pixel
(
	input             clk,            // 48 MHz
	input             reset,
	input             pause,

	input             rom_wr,         // 00000 programs, 10000 pictures, 28000 colours, 28600 microcontroller
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [5:0] in_sys,         // 0-1 start, 2 service, 3 tilt, active low; 4-5 coins, active high
	input       [3:0] in_btn,         // player 1, player 2 on bit 2, active low
	input       [7:0] dial_1, dial_2, // count of the dial of each player

	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output            ce_run,         // 6 MHz, stands still in a pause
	output            frame,          // one clock a picture, not in a pause
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

localparam [2:0] TOP = SHORT ? 3'd1 : 3'd7;
localparam [2:0] MID = SHORT ? 3'd0 : 3'd3;
reg  [2:0] div = 0;
wire [8:0] h, v;
reg  [8:0] h_stop, v_stop;
reg        stop = 0;                  // changes between two clocks of all the chips
always @(posedge clk) begin
	div <= (div == TOP) ? 3'd0 : div + 1'd1;
	// It goes on at the place of the beam where it stopped, up to a picture later, so that a pause changes nothing for the program.
	if (div == TOP) begin
		if (!stop) begin if (pause && h[2:0] == 3'd7) begin stop <= 1; h_stop <= h; v_stop <= v; end end
		else if (!pause && h == h_stop && v == v_stop) stop <= 0;
	end
	if (reset) stop <= 0;
end
assign ce_pix = (div == TOP);
assign ce_run = ce_pix & ~stop;
wire   ce_p   = ce_run;
wire   ce_n   = (div == MID) & ~stop;

wire       vbl_start, vbl_end;
assign     frame  = vbl_start & ~stop;
wire       ce_ym  = ce_run & (h[1:0] == 2'd3);      // 1.5 MHz
wire       ce_mcu = ce_run & (h[2:0] == 3'd7);      // 750 kHz

////////////////////   Z80   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0, wait_n;
reg         wd_reset = 0;

T80pa cpu
(
	.RESET_n(~(reset | wd_reset)), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(wait_n), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

wire mem    = ~mreq_n & (~rd_n | ~wr_n);
wire in_ram = (a[15:12] == 4'hC);
wire in_io  = (a[15:12] == 4'hD);
wire in_vid = (a[15:12] == 4'hE);
wire is_ym  = in_io & (a[4:3] == 0);
wire is_08  = in_io & (a[4:3] == 1);
wire is_10  = in_io & (a[4:3] == 2);
wire is_18  = in_io & (a[4:3] == 3);

reg  wr_l = 0, rd_l = 0;
wire wr     = ~mreq_n & ~wr_n;
wire rd     = ~mreq_n & ~rd_n;
wire wr_one = wr & ~wr_l;             // one clock at the start of a write
wire rd_end = rd_l & ~rd;             // one clock at the end of a read
always @(posedge clk) begin wr_l <= wr; rd_l <= rd; end

// The processor looks at the wait line in the middle of T2
reg t2 = 0;                           // the access is past its first clock
always @(posedge clk) if (mreq_n) t2 <= 0; else if (ce_p) t2 <= 1;
reg ym_done = 0;
always @(posedge clk) if (mreq_n) ym_done <= 0; else if (ce_n & t2 & is_ym) ym_done <= 1;
always @* wait_n = AS_MAME ? 1'b1 : ~((~mreq_n & in_vid & h[0]) | (~mreq_n & is_ym & ~ym_done));

always @(posedge clk) begin
	if ((AS_MAME ? vbl_start : vbl_end) & ~stop) irq <= 1;
	if (~iorq_n & ~m1_n) irq <= 0;
	if (reset | wd_reset) irq <= 0;
end

////////////////////   MEMORY   ////////////////////

reg  [7:0] ctl = 0;                   // D008
wire [7:0] rom_q, ram_q, vid_q0, vid_q1;

rom #(16) prog(.clk(clk), .we(rom_wr && rom_addr[17:16] == 0), .waddr(rom_addr[15:0]), .din(rom_data), .addr({a[15], a[15] ? ctl[4] : a[14], a[13:0]}), .dout(rom_q));
dpram #(11) ram(.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(wr_one & in_ram), .a_dout(ram_q), .b_addr(11'd0), .b_dout());

wire [10:0] vram_a;
wire [15:0] vram_d;
dpram #(11) vram0(.clk(clk), .a_addr(a[11:1]), .a_din(dout), .a_we(wr_one & in_vid & ~a[0]), .a_dout(vid_q0), .b_addr(vram_a), .b_dout(vram_d[15:8]));
dpram #(11) vram1(.clk(clk), .a_addr(a[11:1]), .a_din(dout), .a_we(wr_one & in_vid &  a[0]), .a_dout(vid_q1), .b_addr(vram_a), .b_dout(vram_d[7:0]));

////////////////////   PORTS   ////////////////////

reg  z80_flag = 0, mcu_flag = 0;      // the Z80, the microcontroller has written
wire lock = ~ctl[3];                  // the coin mechanisms are shut
wire [7:0] sys = {~mcu_flag, ~z80_flag, in_sys[5:4] & {2{~lock}}, in_sys[3:0]};

wire [7:0] ym_q;
reg  [7:0] mcu_q = 8'hFF;             // latch from the microcontroller
always @* begin
	din = 8'h00;                      // F000-FFFF: nothing there. The last level needs 00.
	if (!a[15] || !a[14]) din = rom_q;
	if (in_ram) din = ram_q;
	if (in_vid) din = a[0] ? vid_q1 : vid_q0;
	if (is_ym)  din = a[0] ? ym_q : 8'hFF;
	if (is_08)  din = a[2] ? sys : 8'hFF;
	if (is_10)  din = {4'hF, in_btn};
	if (is_18)  din = mcu_q;
	if (~iorq_n) din = 8'hFF;
end

reg [7:0] wd = 0;
always @(posedge clk) begin
	wd_reset <= 0;
	if (wr_one & is_08) ctl <= dout;
	if (vbl_start & ~stop) wd <= wd + 1'd1;
	if (wr_one & is_10) wd <= 0;
	if (wd[7]) begin wd_reset <= 1; if (ce_run & h[2:0] == 0 & wd_reset) wd <= 0; end
	if (reset | wd_reset) ctl <= 0;
	if (reset) begin wd <= 0; wd_reset <= 0; end
end

////////////////////   MICROCONTROLLER   ////////////////////

wire        mcu_reset = reset | ~ctl[7];
wire [10:0] mcu_a;
wire  [7:0] mcu_d, pa_out;
wire  [3:0] pc_out, pc_oe;
wire  [3:0] pc = pc_out | ~pc_oe;     // inputs are pulled up
reg   [7:0] z80_q = 8'hFF;            // latch from the Z80
reg   [7:0] mor = 8'h08;
reg   [7:0] count = 0;                // the dial counter
reg         pc2_l, pc3_l;
wire  [7:0] pa = pa_out & (pc[2] ? 8'hFF : z80_q);

rom #(11) mcu_rom(.clk(clk), .we(rom_wr && rom_addr[17:0] >= 18'h28600 && rom_addr[17:0] < 18'h28E00), .waddr(rom_addr[10:0] - 11'h600), .din(rom_data), .addr(mcu_a), .dout(mcu_d));
always @(posedge clk) if (rom_wr && rom_addr == 18'h28D84) mor <= rom_data;

m68705p mcu
(
	.clk(clk), .ce(ce_mcu), .reset(mcu_reset), .rom_a(mcu_a), .rom_d(mcu_d), .mor(mor),
	.int_n(~z80_flag), .timer_in(AS_MAME ? 1'b1 : (v[7:0] >= 8'd16 && v[7:0] < 8'd240)),
	.pa_in(pa), .pa_out(pa_out), .pb_in(count), .pb_out(), .pb_oe(),
	.pc_in({2'b11, ~mcu_flag, z80_flag}), .pc_out(pc_out), .pc_oe(pc_oe)
);

always @(posedge clk) begin
	pc2_l <= pc[2]; pc3_l <= pc[3];
	if (wr_one & is_18) begin z80_q <= dout; z80_flag <= 1; end
	if (rd_end & rd18)  mcu_flag <= 0;
	if (pc[2] & ~pc2_l) z80_flag <= 0;
	if (~pc[3])         mcu_flag <= 1;
	if (pc[3] & ~pc3_l) mcu_q <= pa;  // on the rising edge: the data stand on port A all along
	if (mcu_reset) begin z80_flag <= 0; mcu_flag <= 0; pc2_l <= 1; pc3_l <= 1; end
end
reg rd18 = 0;
always @(posedge clk) if (rd) rd18 <= is_18;

wire [7:0] dial = ctl[2] ? dial_2 : dial_1;
reg  [7:0] dial_l = 0;
reg        sel_l = 0;
always @(posedge clk) begin
	dial_l <= dial; sel_l <= ctl[2];
	if (AS_MAME) count <= dial;       // MAME: a counter for each player
	else if (sel_l == ctl[2]) count <= count + dial - dial_l;
end

////////////////////   SOUND   ////////////////////

wire [15:0] level;
ym2149 ym
(
	.clk(clk), .ce(ce_ym), .reset(reset | wd_reset),
	.wr_addr(wr_one & is_ym & ~a[0]), .wr_data(wr_one & is_ym & a[0]), .din(dout), .dout(ym_q),
	.port_a(8'hFF), .port_b(dsw), .level(level)
);

// The coupling capacitor, about 6 Hz. In a pause the sound fades out.
reg         [9:0] tick = 0;
reg        [27:0] mean = 0;
wire signed [16:0] ac = $signed({1'b0, level}) - $signed({1'b0, mean[27:12]});
always @(posedge clk) begin
	if (ce_pix) begin
		tick <= tick + 1'd1;
		if (tick[5:0] == 0) mean <= mean + 28'(ac) * 28'sd2;
	end
	audio <= (ac > 17'sd32767) ? 16'sh7FFF : (ac < -17'sd32768) ? 16'sh8000 : ac[15:0];
	if (reset) mean <= {16'h8040, 12'd0};
end

////////////////////   PICTURE   ////////////////////

video video
(
	.clk(clk), .ce_pix(ce_pix), .flip_h(ctl[0]), .flip_v(ctl[1]), .gfx_bank(ctl[5]), .pal_bank(ctl[6]),
	.vram_a(vram_a), .vram_d(vram_d),
	.gfx_wr(rom_wr && rom_addr >= 18'h10000 && rom_addr < 18'h28000), .gfx_waddr(17'(rom_addr - 18'h10000)),
	.prom_wr(rom_wr && rom_addr >= 18'h28000 && rom_addr < 18'h28600), .prom_waddr(rom_addr[10:0]), .rom_data(rom_data),
	.h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .vbl_start(vbl_start), .vbl_end(vbl_end),
	.rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

endmodule
