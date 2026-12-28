//============================================================================
//  Kaneko / Taito M6100211A (Prebillian, Vs. Hot Smash): all but the controls
//
//  12 MHz crystal. Z80B 6 MHz, AY-3-8910 1.5 MHz, MC68705P5 3 MHz.
//  No schematics are known. The parts and the places of the chips are from
//  photos and notes, how they work together from the MAME driver.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module hotsmash_board #(parameter AS_MAME = 0, SHORT = 0)    // simulation: MAME's frame; 2 clocks a pixel
(
	input             clk,            // 48 MHz
	input             reset,
	input             pause,

	input             rom_wr,         // 00000 program, 08000 samples, 10000 pictures, 28000 microcontroller
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1, dsw2,
	input       [5:0] in_sys,         // 1 service, 2-3 start 2 1, 4-5 coin 2 1, active low
	input       [5:0] in_btn,         // 1, 3: second button of player 1, 2, active low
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
reg  [2:0] div = 0, pre = 0;
wire [8:0] h, v;
reg  [8:0] h_stop, v_stop;
reg        stop = 0;                  // changes between two clocks of all the chips
always @(posedge clk) begin
	div <= (div == TOP) ? 3'd0 : div + 1'd1;
	// It goes on at the place of the beam where it stopped, up to a picture later, so that a pause changes nothing for the program.
	if (div == TOP) begin
		if (!stop) begin
			pre <= pre + 1'd1;
			if (pause && pre == 3'd7) begin stop <= 1; h_stop <= h; v_stop <= v; end
		end
		else if (!pause && h == h_stop && v == v_stop) stop <= 0;
	end
	if (reset) stop <= 0;
end
assign ce_pix = (div == TOP);
assign ce_run = ce_pix & ~stop;
wire   ce_p   = ce_run;
wire   ce_n   = (div == MID) & ~stop;
wire   ce_ay  = ce_run & (pre[1:0] == 2'd3);        // 1.5 MHz
wire   ce_mcu = ce_run & (pre == 3'd7);             // 750 kHz

wire   vbl_start, in_vbl;
assign frame = vbl_start & ~stop;

////////////////////   Z80   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         nmi = 0;

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

reg  wr_l = 0, iow_l = 0, ior_l = 0;
wire wr      = ~mreq_n & ~wr_n;
wire iow     = ~iorq_n & ~wr_n & m1_n;
wire ior     = ~iorq_n & ~rd_n & m1_n;
wire wr_one  = wr & ~wr_l;            // one clock at the start of a write
wire iow_one = iow & ~iow_l;
wire ior_end = ior_l & ~ior;          // one clock at the end of a read
reg [10:0] ior_a;
always @(posedge clk) begin wr_l <= wr; iow_l <= iow; ior_l <= ior; if (ior) ior_a <= a[10:0]; end

// 000-1FF colours, 401-403 sound chip, 408 microcontroller, 410 latch, 418 interrupt off, 41A samples
wire io_pal = (a[10] == 0);
wire io_ay  = a[10] & (a[4:3] == 0);
wire io_mcu = a[10] & (a[4:3] == 1);
wire io_ctl = a[10] & (a[4:3] == 2);
wire io_smp = a[10] & (a[4:0] == 5'h1A);

reg  [7:0] ctl = 0;                   // 410: 1-2 coin counters, 3 program bank, 4 interrupt on, 5 flip
always @(posedge clk) begin
	if (iow_one & io_ctl) ctl <= dout;
	if (frame & ctl[4]) nmi <= 1;
	if (ior & a[10] & (a[4:0] == 5'h18)) nmi <= 0;
	if (~ctl[4]) nmi <= 0;
	if (reset) begin ctl <= 0; nmi <= 0; end
end

////////////////////   MEMORY   ////////////////////

wire [7:0] rom_q, ram_q, smp_q;
// the second program ROM is not on this board: 8000-BFFF reads 00 as in MAME
rom #(15) prog(.clk(clk), .we(rom_wr && rom_addr[17:15] == 0), .waddr(rom_addr[14:0]), .din(rom_data), .addr(a[14:0]), .dout(rom_q));
rom #(15) samples(.clk(clk), .we(rom_wr && rom_addr[17:15] == 1), .waddr(rom_addr[14:0]), .din(rom_data), .addr(smp_a), .dout(smp_q));
wire in_ram = (a[15:13] == 3'b111);
dpram #(13) ram(.clk(clk), .a_addr(a[12:0]), .a_din(dout), .a_we(wr_one & in_ram), .a_dout(ram_q), .b_addr(13'd0), .b_dout());
wire [7:0] pal_q;
dpram #(9) pal(.clk(clk), .a_addr(a[8:0]), .a_din(dout), .a_we(iow_one & io_pal & ~a[9]), .a_dout(pal_q), .b_addr(9'd0), .b_dout());

wire [7:0] ay_q;
reg  [7:0] mcu_q = 0;
always @* begin
	din = 8'h00;
	if (~a[15]) din = rom_q;
	if (in_ram) din = ram_q;
	if (~iorq_n) begin
		din = 8'hFF;
		if (io_pal) din = a[9] ? 8'hFF : pal_q;
		if (io_ay)  din = ay_q;
		if (io_mcu) din = mcu_q;
	end
end

////////////////////   MICROCONTROLLER   ////////////////////

reg         z80_flag = 0, mcu_flag = 0;   // the Z80, the microcontroller has written
wire [10:0] mcu_a;
wire  [7:0] mcu_d, pb_out, pb_oe;
wire  [3:0] pc_out, pc_oe;
wire  [3:0] pc = pc_out | ~pc_oe;
wire  [7:0] pb = pb_out | ~pb_oe;
reg   [7:0] z80_q = 0, pa = 8'hFF;
reg   [7:0] mor = 8'hC8;
reg         pc3_l = 1;
wire        strobe = pc3_l & ~pc[3];

rom #(11) mcu_rom(.clk(clk), .we(rom_wr && rom_addr[17:11] == 7'b1010000), .waddr(rom_addr[10:0]), .din(rom_data), .addr(mcu_a), .dout(mcu_d));
always @(posedge clk) if (rom_wr && rom_addr == 18'h28784) mor <= rom_data;

m68705p mcu
(
	.clk(clk), .ce(ce_mcu), .reset(reset), .rom_a(mcu_a), .rom_d(mcu_d), .mor(mor),
	.int_n(~z80_flag), .timer_in(1'b1),
	.pa_in(pa), .pa_out(), .pb_in(8'hFF), .pb_out(pb_out), .pb_oe(pb_oe),
	.pc_in(4'hF), .pc_out(pc_out), .pc_oe(pc_oe)
);

// Dials: a clock line that changes at each step and a line for the direction. The two are swapped for player 2.
wire [1:0] q1, q2;                    // direction, clock
dial_steps #(AS_MAME) s1(.clk(clk), .seen(strobe && pc[2:0] == 3'd6), .count(dial_1), .q(q1));
dial_steps #(AS_MAME) s2(.clk(clk), .seen(strobe && pc[2:0] == 3'd7), .count(dial_2), .q(q2));

always @(posedge clk) begin
	pc3_l <= pc[3];
	if (iow_one & io_mcu) begin z80_q <= dout; z80_flag <= 1; end
	if (ior_end & ior_a[10] & (ior_a[4:3] == 1)) mcu_flag <= 0;
	if (strobe) begin
		pa <= 8'hFF;
		case (pc[2:0])
			0: pa <= dsw1;
			1: pa <= dsw2;
			3: begin pa <= z80_q; z80_flag <= 0; end
			5: begin mcu_q <= pb; mcu_flag <= 1; end
			6: pa <= {4'b0001, q1[1], q1[0], 2'b00};
			7: pa <= {4'b0001, q2[0], q2[1], 2'b00};
			default: ;
		endcase
	end
	if (reset) begin z80_flag <= 0; mcu_flag <= 0; pc3_l <= 1; pa <= 8'hFF; end
end

////////////////////   SOUND   ////////////////////

wire [3:0] la, lb, lc;
ay8910 ay
(
	.clk(clk), .ce(ce_ay), .reset(reset),
	.wr_addr(iow_one & io_ay & (a[1:0] == 2'd3)), .wr_data(iow_one & io_ay & (a[1:0] == 2'd2)), .din(dout), .dout(ay_q),
	.port_a({~mcu_flag, ~z80_flag, in_btn}), .port_b({AS_MAME ? 1'b0 : ~in_vbl, 1'b1, in_sys}),
	.lev_a(la), .lev_b(lb), .lev_c(lc)
);

// Samples: 8 bits without sign, 3906 a second, from a multiple of 80 to the first FF
reg [14:0] smp_a = 0;
reg [10:0] smp_t = 0;
reg        play = 0;
reg  [7:0] smp = 8'h80;
always @(posedge clk) begin
	if (ce_run) begin
		if (smp_t == 11'd1535) smp_t <= 0; else smp_t <= smp_t + 1'd1;
		if (smp_t == 11'd1 & play) begin
			if (smp_q == 8'hFF || smp_a == 15'h7FFF) begin play <= 0; smp <= 8'h80; end
			else smp <= smp_q;
		end
		if (smp_t == 11'd1535 & play) smp_a <= smp_a + 1'd1;
	end
	if (iow_one & io_smp) begin smp_a <= {dout, 7'd0}; play <= 1; smp_t <= 0; end
	if (reset) begin play <= 0; smp <= 8'h80; end
end

// levels of an AY-3-8910 as measured by the MAME project (load 1000 ohms), 0.30 for each channel, 0.50 for the samples
function [11:0] vol(input [3:0] n);
	case (n)
		0:  vol = 0;    1:  vol = 2694; 2:  vol = 2702; 3:  vol = 2714; 4:  vol = 2733; 5:  vol = 2760; 6:  vol = 2793; 7:  vol = 2867;
		8:  vol = 2901; 9:  vol = 3038; 10: vol = 3181; 11: vol = 3310; 12: vol = 3477; 13: vol = 3682; 14: vol = 3871; 15: vol = 4095;
	endcase
endfunction
reg [13:0] ay_sum;
reg [15:0] mix;                       // 0-FFFF
reg  [5:0] tick = 0;
reg [27:0] mean = 0;
wire signed [16:0] ac = $signed({1'b0, mix}) - $signed({1'b0, mean[27:12]});
always @(posedge clk) begin
	ay_sum <= vol(la) + vol(lb) + vol(lc);
	mix    <= {smp, 7'd0} + ay_sum + ay_sum[13:3] + ay_sum[13:4];     // x 1.19
	if (ce_pix) begin
		tick <= tick + 1'd1;
		if (tick == 0) mean <= mean + 28'(ac) * 28'sd2;              // a coupling capacitor, about 7 Hz
	end
	audio <= (ac > 17'sd32767) ? 16'sh7FFF : (ac < -17'sd32768) ? 16'sh8000 : ac[15:0];
	if (reset) mean <= {16'h4000, 12'd0};
end

////////////////////   PICTURE   ////////////////////

video #(AS_MAME) video
(
	.clk(clk), .ce_pix(ce_pix), .flip(ctl[5]),
	.mem_wr(wr_one & in_ram), .mem_a(a[12:0]), .mem_d(dout), .pal_wr(iow_one & io_pal & ~a[9]), .pal_wa(a[8:0]),
	.gfx_wr(rom_wr && rom_addr >= 18'h10000 && rom_addr < 18'h28000), .gfx_waddr(17'(rom_addr - 18'h10000)), .rom_data(rom_data),
	.h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .vbl_start(vbl_start), .in_vbl(in_vbl),
	.rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

endmodule

// The microcontroller counts the steps by looking at the lines again and again. A dial that jumps would lose
// steps, so the lines take one step each time it has looked: none is lost, about 3000 a second.
module dial_steps #(parameter AS_MAME = 0)
(
	input            clk,
	input            seen,           // the microcontroller has read the two lines
	input      [7:0] count,
	output     [1:0] q               // direction (1 = down), clock
);
reg [7:0] pos = 0;
reg       dir = 0;
wire [7:0] d = count - pos;
always @(posedge clk) begin
	if (AS_MAME) begin
		if (d != 0) begin dir <= d[7]; pos <= count; end
	end
	else if (seen && d != 0) begin dir <= d[7]; pos <= d[7] ? pos - 1'd1 : pos + 1'd1; end
end
assign q = {dir, pos[0]};
endmodule
