//============================================================================
//  Alien Invaders board (Forbes?, about 1980)
//
//    6502, 6 ROMs of 1 KB, one small PROM that was never read out, RAM.
//
//      0000-01FF  RAM; the interrupt starts at 0000, in a program copied there
//      0400-0BFF  RAM, the picture: 128 x 128 dots, one bit each, bit 0 first
//      0C00-0FFF  RAM
//      2000 W     tone
//      4000 R     bit 4 coin, low = in
//      6000 R     switches, bits 2-0
//      8000-8004  bit 5 fire, right, left, start 1, start 2, high = pressed;
//                 bits 4-0 the processor cycle within the line, see below
//      A000 W     once a picture, start of the vertical retrace
//      C000-CFFF  the PROM, 16 bytes over and over
//      E000-E3FF, EC00-FFFF  ROM
//      E400 W     4 = tone on, 3 = off
//      E800 W     takes back the interrupt
//
//  How the picture is made (no drawing of the board is known, this follows
//  from the program): the processor itself is the address counter of the
//  picture. For each of the 128 lines the interrupt program calls C400, C410
//  ... CBF0. The PROM answers with 15 instructions that do nothing and a
//  return, so the processor steps through 16 addresses. The lower 12 bits of
//  these are at the same time 0400-0BFF, the picture memory, and its bytes go
//  to the monitor. One round of this loop takes 64 cycles, that is 64 us and
//  15.625 kHz at 1 MHz. Before the first line the program reads the cycle
//  counter and waits so that every picture starts on the same cycle.
//
//  Here the bytes are caught in the same way, in a memory for two pictures,
//  and shown from there on 240 lines. The original draws 128 lines only, and
//  a monitor that is set for other games would show a small picture.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module alinvade_board
#(
	parameter K    = 4,       // clock = 12 MHz x K. The simulation takes 1
	parameter MAME = 0        // 1: 2 MHz, 60 Hz and no cycle counter, as MAME 0.276; 2: with the counter. Only to compare
)
(
	input             clk,
	input             reset,
	input             pause,

	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [4:0] in,          // fire, right, left, start 1, start 2; high = pressed
	input             coin,        // high = pressed
	input       [2:0] dsw,

	input             board_size,  // the 128 lines and 32 us of the board
	input             flip,
	input             white,       // without the coloured foil
	input             tone_on,
	input       [3:0] h_adj,       // two's complement
	input       [3:0] v_adj,       // 0..7, 8..11 = -4..-1

	output reg        ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output signed [15:0] audio
);

////////////////////   TIME   ////////////////////

// 64 cycles of 1 us = 15.625 kHz, 262 lines = 59.637 Hz
localparam [8:0] V_LAST = 9'd261, V_IRQ = 9'd112;

reg [5:0] sub = 0;           // clocks of a cycle
reg [5:0] hc = 0;            // cycle of the line
reg [8:0] v = 0;
wire      sub_end  = (sub == (MAME ? 1 : 12*K-1));
wire      line_end = sub_end && (hc == 6'd63);

always @(posedge clk) begin
	sub <= sub_end ? 6'd0 : sub + 1'd1;
	if (sub_end) hc <= hc + 1'd1;
	if (line_end) v <= (v == V_LAST) ? 9'd0 : v + 1'd1;
end

wire irq_time = line_end && (v == V_IRQ - 1'd1);

// The pause begins and ends where the interrupt comes, so the program doesn't notice it
reg halt = 0;
always @(posedge clk) if (irq_time) halt <= pause;

// The program sees a coin only while it runs, and only 18 pictures after the last one. So coins that
// come during a pause or too fast wait here: each is held at least 3 pictures of the running game,
// longer if the button is, and then released for 20.
reg        coin_old = 0, coin_hi = 0;
reg  [3:0] coins = 0;
reg  [4:0] coin_t = 0;
wire       coin_new  = coin & ~coin_old;
wire       coin_take = !coin_hi && coin_t == 0 && coins != 0;
always @(posedge clk) begin
	coin_old <= coin;
	coins <= coins + 4'(coin_new && coins != 4'd15) - 4'(coin_take);
	if (coin_take) begin coin_hi <= 1; coin_t <= 5'd4; end
	else if (irq_time && !pause) begin
		if (coin_t != 0) coin_t <= coin_t - 1'd1;
		else if (coin_hi && (!coin || coins != 0)) begin coin_hi <= 0; coin_t <= 5'd20; end
	end
	if (reset) begin coins <= 0; coin_hi <= 0; coin_t <= 0; end
end
wire coin_in = MAME ? coin : coin_hi;

// MAME's timing for the comparison: 2 MHz, three pictures have 100000 cycles.
reg  [15:0] mc = 0;
reg   [1:0] mf = 0;
wire        m_end = (mc == 16'd33332 + (mf == 0));
wire        ce_cycle = sub_end & ~halt;
always @(posedge clk) if (ce_cycle && !reset) begin
	mc <= m_end ? 16'd0 : mc + 1'd1;
	if (m_end) mf <= (mf == 2) ? 2'd0 : mf + 1'd1;
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
wire        cpu_we, cpu_sync;
reg   [7:0] cpu_di;
reg         irq = 0;

cpu6502 cpu
(
	.clk(clk), .ce(ce_cycle), .reset(reset),
	.irq_n(~irq), .nmi_n(1'b1),
	.addr(a), .din(cpu_di), .dout(cpu_do), .we(cpu_we), .sync(cpu_sync)
);

wire wr = cpu_we & ce_cycle;
always @(posedge clk) begin
	if (wr && a[15:10] == 6'b111010) irq <= 0;
	if (MAME ? (ce_cycle & m_end) : (irq_time & ~pause)) irq <= 1;
	if (reset) irq <= 0;
end

////////////////////   MEMORY   ////////////////////

// 12 address lines for RAM: C400-CBFF reads the picture while the PROM feeds the processor
// MAME has no RAM at 0E00-0FFF. The program needs it: with two players it keeps the shields of
// the second one in 0DF1-0E48, and in MAME most of them are lost.
wire ram_cs = (a[15:12] == 0) && !(MAME && ((a[11:9] == 3'b001) || (a[11:9] == 3'b111)));
wire [7:0] ram_q, rom_q;
dpram #(12) ram (.clk(clk), .a_addr(a[11:0]), .a_din(cpu_do), .a_we(wr & ram_cs), .a_dout(ram_q), .b_addr(12'd0), .b_dout());

// The ROM files one after another: E000, EC00, F000, F400, F800, FC00
wire [2:0] rom_page = (a[12:10] == 0) ? 3'd0 : a[12:10] - 3'd2;
dpram #(13) rom (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(), .b_addr({rom_page, a[9:0]}), .b_dout(rom_q));

wire [7:0] prom_q = (a[3:0] == 4'hF) ? 8'h60 : 8'hEA;      // RTS, NOP. Not read out from a board!

wire [4:0] count = (MAME == 1) ? 5'd0 : (MAME == 2) ? mc[4:0] : hc[4:0];
wire       key   = (a[2:0] <= 3'd4) && in[a[2:0]];

always_comb begin
	cpu_di = 8'h00;
	case (a[15:13])
		3'd0: if (ram_cs) cpu_di = ram_q;
		3'd2: cpu_di = {3'b111, ~coin_in, 4'b1111};
		3'd3: cpu_di = {5'd0, dsw};
		3'd4: cpu_di = {2'b00, key, count};
		3'd6: if (!a[12]) cpu_di = prom_q;
		3'd7: if (a[12:10] == 0 || a[12:10] >= 3'd3) cpu_di = rom_q;
		default: ;
	endcase
end

////////////////////   PICTURE MEMORY   ////////////////////

wire  [11:0] shown = a[11:0] - 12'h400;
wire         scan  = (a[15:12] == 4'hC) && !shown[11] && !cpu_we;
reg          front = 0, full = 0;
wire         turn  = line_end && (v == V_LAST);
wire  [10:0] fb_addr;
wire   [7:0] fb_q;
dpram #(12) fb (.clk(clk), .a_addr({~front, shown[10:0]}), .a_din(ram_q), .a_we(scan & ce_cycle & ~reset), .a_dout(), .b_addr({front, fb_addr}), .b_dout(fb_q));

always @(posedge clk) begin
	if (scan && ce_cycle && (&shown[10:0])) full <= 1;
	if (turn && full) begin front <= ~front; full <= 0; end
	if (reset) full <= 0;
end

////////////////////   BEAM   ////////////////////

// 192 dots of 250/3 ns x 4 a line; with the size of the board 256 dots of 250 ns
// All of this is taken over at the end of the last line, far from both syncs, so no pulse is ever cut
reg        sm = 0, fl = 0;
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (turn) begin sm <= board_size; fl <= flip; ha <= h_adj; va <= v_adj; end

reg  [4:0] ds = 0;
reg  [7:0] h = 0;
wire       ds_end = (ds == (sm ? 3*K-1 : 4*K-1));
always @(posedge clk) begin
	ds <= ds_end ? 5'd0 : ds + 1'd1;
	if (ds_end) h <= h + 1'd1;
	if (line_end) begin ds <= 0; h <= 0; end
end

// 128 rows on 240 lines, 8/15 of a row a line. A line on the border of two rows gets a part of both
reg  [6:0] row = 0;
reg  [3:0] rem = 0;
always @(posedge clk) if (line_end) begin
	if (v == V_LAST) begin row <= 0; rem <= 0; end
	else if (sm) begin row <= 7'(v + 9'd1 - 9'd56); rem <= 0; end
	else if (rem >= 4'd7) begin row <= row + 1'd1; rem <= rem - 4'd7; end
	else rem <= rem + 4'd8;
end
wire [3:0] part = (rem <= 4'd7) ? 4'd8 : 4'd15 - rem;       // eighths of the upper row

wire [7:0] hp   = sm ? h - 8'd21 : h;                       // the small picture has the same middle
wire       hact = ~hp[7];
wire       vact = sm ? (v >= 9'd56 && v < 9'd184) : (v < 9'd240);
wire [6:0] x    = hp[6:0] ^ {7{fl}};
wire [6:0] y    = (row + {6'd0, ds != 0}) ^ {7{fl}};
assign     fb_addr = {y, x[6:3]};
reg        dot_a = 0;
always @(posedge clk) if (ds == 5'd1) dot_a <= fb_q[x[2:0]];
wire       dot_b = fb_q[x[2:0]];

wire [3:0] level = (dot_a ? part : 4'd0) + (dot_b ? 4'd8 - part : 4'd0);
reg  [7:0] bright;                                          // eighths of the light, for a gamma of 2.2
always_comb case (level)
	0: bright = 8'd0;   1: bright = 8'd99;  2: bright = 8'd136; 3: bright = 8'd163; 4: bright = 8'd186;
	5: bright = 8'd206; 6: bright = 8'd224; 7: bright = 8'd240; default: bright = 8'd255;
endcase

// The foil on the glass, colours and borders from MAME's layout
wire [23:0] foil = white ? 24'hFFFFFF : (x < 7'd24) ? 24'hFFFF99 : (x < 7'd83) ? 24'h40FFA6 : 24'hFF2020;
function [7:0] dim(input [7:0] c, input [7:0] b);
	reg [15:0] p;
	begin p = c * b + 16'd255; dim = p[15:8]; end
endfunction

// The sync has its own counter, so changing the size of the picture doesn't move it
reg  [4:0] sd = 0;
reg  [7:0] sh = 0;
wire       sd_end = (sd == 4*K-1);
always @(posedge clk) begin
	sd <= sd_end ? 5'd0 : sd + 1'd1;
	if (sd_end) sh <= sh + 1'd1;
	if (line_end) begin sd <= 0; sh <= 0; end
end
wire [7:0] hs_at = 8'd149 - {{4{ha[3]}}, ha};
wire       hs    = (sh >= hs_at) && (sh < hs_at + 8'd14);
wire [8:0] vs_at = 9'd244 + (va[3] ? {7'h7F, va[1:0]} : {6'd0, va[2:0]});

always @(posedge clk) begin
	ce_pix <= 0;
	if (ds_end || line_end) begin
		ce_pix <= 1;
		rgb    <= (hact && vact) ? {dim(foil[23:16], bright), dim(foil[15:8], bright), dim(foil[7:0], bright)} : 24'd0;
		hblank <= ~hact;
		vblank <= ~vact;
		hsync  <= hs;
		// the vertical sync changes together with the horizontal one
		if (hs && !hsync) vsync <= (v >= vs_at) && (v < vs_at + 9'd3);
	end
end

////////////////////   TONE   ////////////////////

// Nobody knows the real sound. This is MAME's guess: 75 kHz divided by
// (256 - n) with n from the byte at 2000, then a counter 0-5 on two resistors.
// It is heard only with the option.
reg  [7:0] note = 0;
reg        gate = 0;
reg  [9:0] div = 0;
reg  [7:0] cnt = 0;
reg  [2:0] step = 0;
wire       tick = (div == 160*K-1);
wire [7:0] load = {note[5:0] ^ 6'h3F, 2'b00};
always @(posedge clk) begin
	if (wr && a[15:13] == 3'd1) note <= cpu_do;
	if (wr && a[15:10] == 6'b111001) gate <= (cpu_do == 8'd4);
	div <= tick ? 10'd0 : div + 1'd1;
	if (tick) begin
		if (cnt == 8'hFF) begin cnt <= load; step <= (step == 3'd5) ? 3'd0 : step + 1'd1; end
		else cnt <= cnt + 1'd1;
	end
	if (reset) begin note <= 0; gate <= 0; end
end

wire signed [15:0] wave = (step < 2) ? 16'sd0 : (step == 2) ? 16'sd2440 : (step < 5) ? 16'sd9560 : 16'sd12000;
// 10 kohm and 0.1 uF after it: 159 Hz high pass, one step each 75 kHz tick (1/75)
reg  signed [23:0] low = 0;
wire signed [16:0] high = {wave[15], wave} - {low[23], low[23:8]};
reg  signed [15:0] out = 0;
always @(posedge clk) if (tick) begin
	low <= low + ((24'(high) * 24'sd7) >>> 1);          // 3.5/256 = 1/73
	out <= (gate && tone_on && !halt) ? 16'(high) : 16'sd0;
end
assign audio = out;

endmodule
