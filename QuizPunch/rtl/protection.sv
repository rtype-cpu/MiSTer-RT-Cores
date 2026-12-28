//============================================================================
//  Quiz Punch: what is in the epoxy block next to the Z80
//
//  A 68705P5 with its real program and a 93C46. The Z80 writes to port E0 and
//  reads from it, and waits each time until the 68705 has answered.
//
//  Port A: data, one latch for each direction. (With a single one, as in MAME
//          0.289, the 68705 overwrites what the Z80 has just sent.)
//  Port B: 0 low = the Z80 reads, 1 low = it has written, 3 low = one of both,
//          2 rising = answer taken over, the Z80 goes on.
//          5 is pulsed low at the start, and by the timer when the Z80 asked
//          for nothing for 0.93 s: a watchdog. Not connected here, as in MAME.
//          If it was the reset of the Z80, every start would be broken off after
//          0.84 s, and a coin while the title fades would restart the game.
//          6 and 7 are written once at the start, their use is unknown.
//  Port C: 0 clock, 1 select, 2 data to, 3 data from the EEPROM.
//
//  Quiz Punch 2 has a COP402 with its own program ROM instead: L is the data, G0 falling = answer ready, the Z80 goes on;
//  IN0 low = the Z80 waits, IN1 = it reads, IN2 = it has written; D0 selects the EEPROM, which hangs on SK, SO and SI.
//  After a reset the Z80 waits for the first "ready", as in MAME.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module protection
(
	input             clk,
	input             mcu_clk, pre,     // the same as clk; in the simulation without its idle edges
	input             ce,           // 1 MHz: 4 MHz crystal / 4
	input             reset,
	input             second,       // Quiz Punch 2

	input             io,           // the Z80 is at port E0
	input             io_wr,
	input       [7:0] din,
	output reg  [7:0] dout = 8'hFF,
	output            wait_n,

	input             rom_wr,
	input      [10:0] rom_addr,
	input       [7:0] rom_data,

	input             nv_wr,
	input       [6:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,
	output reg        nv_changed
);

wire  [7:0] pa_out, pb_out, pb_oe;
wire  [3:0] pc_out, pc_oe;
wire        ee_do, wrote;

reg  [7:0] to_mcu = 0, l_last = 0;
reg        pending = 0, written = 0, io_l = 0, done = 0, run_l = 1;
wire [7:0] pb = pb_out | ~pb_oe;        // pull-ups
wire [3:0] pc = pc_out | ~pc_oe;
wire       run = pb[2];

reg        boot = 0;                    // Quiz Punch 2: no "ready" yet since the reset
assign wait_n    = (~io | done) & ~boot;

wire [7:0] l_out;
wire       l_oe, cop_so, cop_sk;
wire [3:0] cop_g, cop_d;
wire       ready = second ? ~cop_g[0] : run;       // its rising edge releases the Z80

always @(posedge clk) begin
	io_l  <= io;
	run_l <= ready;
	if (l_oe) l_last <= l_out;
	if (io & ~io_l) begin
		pending <= 1; written <= io_wr;
		if (io_wr) to_mcu <= din;
	end
	if (ready & ~run_l) begin
		boot <= 0;
		if (pending) done <= 1;
		pending <= 0;
		dout <= second ? (l_oe ? l_out : l_last) : pa_out;
	end
	if (!io) begin done <= 0; pending <= 0; end
	if (reset) begin pending <= 0; done <= 0; run_l <= 1; dout <= 8'hFF; boot <= second; l_last <= 0; end
end

reg  [7:0] mor = 0;
wire [10:0] rom_a;
wire  [9:0] cop_a;
wire  [7:0] rom_q;
dpram #(11) rom (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(), .b_addr(second ? {1'b0, cop_a} : rom_a), .b_dout(rom_q));
always @(posedge clk) if (rom_wr && rom_addr == 11'h784) mor <= rom_data;

wire       c_ce, c_rst, c_ee, c_wait, c_wr;
wire [7:0] c_rom, c_to, c_mor;
hold #(29) mcu_in (.pre(pre), .d({ce, reset | second, ee_do, pending, written, rom_q, to_mcu, mor}), .q({c_ce, c_rst, c_ee, c_wait, c_wr, c_rom, c_to, c_mor}));
m68705p mcu
(
	.clk(mcu_clk), .ce(c_ce), .reset(c_rst),
	.rom_a(rom_a), .rom_d(c_rom), .mor(c_mor),
	.int_n(1'b1), .timer_in(1'b1),
	.pa_in(c_to), .pa_out(pa_out),
	.pb_in({4'hF, ~c_wait, 1'b1, ~(c_wait & c_wr), ~(c_wait & ~c_wr)}), .pb_out(pb_out), .pb_oe(pb_oe),
	.pc_in({c_ee, 3'b111}), .pc_out(pc_out), .pc_oe(pc_oe)
);

// 4 MHz / 16: 4 us for each instruction cycle
reg [1:0] quarter = 0;
always @(posedge clk) if (ce) quarter <= quarter + 1'd1;
cop402 cop
(
	.clk(clk), .ce(ce && quarter == 0), .half(ce && quarter == 2), .reset(reset | ~second),
	.rom_a(cop_a), .rom_d(rom_q),
	.l_in(l_oe ? l_out : to_mcu), .l_out(l_out), .l_oe(l_oe),
	.in({1'b1, written, ~written, ~pending}), .g_in(cop_g), .g(cop_g), .d(cop_d),
	.si(ee_do), .so(cop_so), .sk(cop_sk)
);

eeprom_93c46 eeprom
(
	.clk(clk), .ce(ce), .reset(reset), .cs(second ? cop_d[0] : pc[1]), .sk(second ? cop_sk : pc[0]), .di(second ? cop_so : pc[2]), .do_o(ee_do),
	.nv_wr(nv_wr), .nv_addr(nv_addr), .nv_din(nv_din), .nv_dout(nv_dout), .wrote(wrote)
);

always @(posedge clk) nv_changed <= wrote & ~reset;

endmodule
