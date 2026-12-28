//============================================================================
//  SNK Safari Rally board (1979)
//
//  0000-17FF  program
//  2000-27FF  one of two 2K memory banks: 000-3FF foreground, 400-7FF
//             background. What the screen doesn't show is the work memory.
//  2800-2BFF  write: bit 0 selects the bank, for the CPU and for the screen
//  2C00-2FFF  write: background scroll
//  3000-33FF  write: sound
//  3400-37FF  write: 00 once at the start, purpose unknown, left out
//  3800-3BFF  read:  controls
//  3C00-3FFF  read:  switches, bit 7 is low during the blank lines
//
//  Memory map and colours: MAME safarir.cpp (BSD-3-Clause, Zsolt Vasvari).
//
//  clk is 44 MHz. The three CPU_ numbers set the CPU clock: twice per clock
//  state the sum of ADD goes over MOD. They and H_TOTAL are only changed for
//  the comparison with MAME.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module safarir_board #(parameter PIX = 8, H_TOTAL = 352, HS_START = 292,
	CPU_MOD = 44, CPU_ADD_2M = 4, CPU_ADD_1M5 = 3)
(
	input             clk,
	input             reset,
	input             pause,
	input             cpu_slow,     // 1.5 instead of 2 MHz

	// 0000-17FF program, 1800-1BFF background, 1C00-1FFF foreground characters
	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] inputs,
	input       [6:0] dsw,

	input             flip,         // not on the original board
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [3:0] div = 0;
assign ce_pix = (div == PIX - 1);
always @(posedge clk) div <= ce_pix ? 4'd0 : div + 1'd1;

// The CPU has its own 18 MHz crystal: 1/9 (as the 8224 clock chip does) or 1/12
reg  [15:0] cpu_acc = 0;
reg         f1 = 0, f2 = 0, phase = 0;
wire [15:0] cpu_next = cpu_acc + (cpu_slow ? CPU_ADD_1M5[15:0] : CPU_ADD_2M[15:0]);
always @(posedge clk) begin
	f1 <= 0;
	f2 <= 0;
	if (!pause) begin
		if (cpu_next >= CPU_MOD) begin
			cpu_acc <= cpu_next - CPU_MOD[15:0];
			phase   <= ~phase;
			f1      <= ~phase;
			f2      <= phase;
		end
		else cpu_acc <= cpu_next;
	end
end

wire [8:0] h;
wire [7:0] v;
wire       hb, vb, hs, vs;
video_timing #(.H_TOTAL(H_TOTAL), .HS_START(HS_START)) timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// ---------------------------------------------------------------- CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        sync, wr_n;
reg         rst = 1;
always @(posedge clk) rst <= reset;

cpu8080 cpu
(
	.clk(clk), .f1(f1), .f2(f2), .reset(rst),
	.a(a), .dout(cpu_do), .din(cpu_di), .sync(sync), .wr_n(wr_n),
	.irq(1'b0), .inte()
);

// The program has no IN, OUT or interrupts, so every cycle is a memory cycle.
reg  wr_old = 1;
always @(posedge clk) wr_old <= wr_n;
wire wr = wr_old & ~wr_n;            // one clock per write

wire low16k   = (a[15:14] == 2'b00);
wire rom_sel  = low16k & ~a[13] & ~(a[12] & a[11]);
wire ram_sel  = low16k & (a[13:11] == 3'b100);
wire bank_sel = low16k & (a[13:10] == 4'b1010);
wire scr_sel  = low16k & (a[13:10] == 4'b1011);
wire snd_sel  = low16k & (a[13:10] == 4'b1100);
wire in_sel   = low16k & (a[13:10] == 4'b1110);
wire dsw_sel  = low16k & (a[13:10] == 4'b1111);

reg       bank;
reg [7:0] scroll, snd;
always @(posedge clk) begin
	if (wr & bank_sel) bank   <= cpu_do[0];
	if (wr & scr_sel)  scroll <= cpu_do;
	if (wr & snd_sel)  snd    <= cpu_do;
	if (rst) begin
		bank   <= 0;
		scroll <= 0;
		snd    <= 0;
	end
end

wire [7:0] rom_q, fg_ram_q, bg_ram_q;
always @(posedge clk) begin
	if      (rom_sel) cpu_di <= rom_q;
	else if (ram_sel) cpu_di <= a[10] ? bg_ram_q : fg_ram_q;
	else if (in_sel)  cpu_di <= inputs;
	else if (dsw_sel) cpu_di <= {~vb, dsw};
	else              cpu_di <= 8'h00;
end

dpram #(13) rom
(
	.clk(clk),
	.a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(),
	.b_addr(a[12:0]), .b_dout(rom_q)
);

// ---------------------------------------------------------------- screen
//
// Three steps of one pixel each: address, character code, character line.
// Flip counts the visible picture backwards, before the scroll is added.

wire [7:0] x = h[7:0] ^ {8{flip}};
wire [7:0] y = flip ? 8'd207 - v : v;

reg [7:0] fx0, bx0, y0;
wire [7:0] fg_code, bg_code;
dpram #(11) fg_ram
(
	.clk(clk),
	.a_addr({bank, a[9:0]}), .a_din(cpu_do), .a_we(wr & ram_sel & ~a[10]), .a_dout(fg_ram_q),
	.b_addr({bank, y0[7:3], fx0[7:3]}), .b_dout(fg_code)
);
dpram #(11) bg_ram
(
	.clk(clk),
	.a_addr({bank, a[9:0]}), .a_din(cpu_do), .a_we(wr & ram_sel & a[10]), .a_dout(bg_ram_q),
	.b_addr({bank, y0[7:3], bx0[7:3]}), .b_dout(bg_code)
);

reg  [9:0] fg_a, bg_a;
wire [7:0] fg_q, bg_q;
dpram #(10) bg_rom
(
	.clk(clk),
	.a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[12:10] == 3'd6)), .a_dout(),
	.b_addr(bg_a), .b_dout(bg_q)
);
dpram #(10) fg_rom
(
	.clk(clk),
	.a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[12:10] == 3'd7)), .a_dout(),
	.b_addr(fg_a), .b_dout(fg_q)
);

// Colours: bit 2 red, 1 green, 0 blue. Bit 7 of the code makes the character
// white or yellow, else the place in the memory makes the colour.
wire [9:0] bg_i = {y0[7:3], bx0[7:3]};
wire [9:0] fg_i = {y0[7:3], fx0[7:3]};
reg  [2:0] fg_c, bg_c;
reg        fg_solid;
reg  [2:0] fx1, bx1;

reg  [4:0] d0, d1, d2;               // blank and sync, delayed with the picture
wire [4:0] d_in = {hb, vb, hs, vs, 1'b0};

wire fg_dot = fg_q[fx1];
wire bg_dot = bg_q[bx1];

always @(posedge clk) if (ce_pix) begin
	fx0 <= x;
	bx0 <= x + scroll;
	y0  <= y;
	d0  <= d_in;

	fg_a     <= {fg_code[6:0], y0[2:0]};
	bg_a     <= {bg_code[6:0], y0[2:0]};
	fx1      <= fx0[2:0];
	bx1      <= bx0[2:0];
	fg_solid <= (fx0[7:3] < 5'd3);
	fg_c     <= fg_code[7] ? 3'd7 : {~fg_i[2], fg_i[2:1]};
	bg_c[2]  <= bg_code[7];
	bg_c[1]  <= bg_code[7] | bg_i[2];
	bg_c[0]  <= ~bg_code[7] & (~bg_i[2] | (bg_i[8] ? (bg_i[7:6] != 2'b00) : (bg_i[7:6] == 2'b10)));
	d1       <= d0;

	rgb <= 24'd0;
	if (!d1[4] && !d1[3]) begin
		if (fg_dot)                 rgb <= {{8{fg_c[2]}}, {8{fg_c[1]}}, {8{fg_c[0]}}};
		else if (bg_dot & ~fg_solid) rgb <= {{8{bg_c[2]}}, {8{bg_c[1]}}, {8{bg_c[0]}}};
	end
	{hblank, vblank, hsync, vsync} <= d1[4:1];
end

// ---------------------------------------------------------------- sound

sound sound (.clk(clk), .reset(rst), .pause(pause), .data(snd), .audio(audio));

endmodule
