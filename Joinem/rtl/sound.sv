//============================================================================
//  Joinem board: sound half
//
//  Z80 with an AY-3-8910. After the schematic of Jack the Giantkiller:
//
//  * Processor, sound chip and the divider of the timer all run on the line
//    "PS (2H)", 1.5 MHz. MAME gives 3 MHz to the processor.
//  * Port B of the chip is the timer: 1.5 MHz / 512, then a 74LS90. Bit 0 is
//    at ground, bits 1, 2 and 5 are open and read 1. MAME gives 0 for them, so
//    the drivers that wait for the value F6 do not work there, and it uses
//    another timer for them. With the wiring of the schematic F6 comes 293
//    times a second.
//  * Super Triv: port B drives lamps, and the program takes bit 4 of port A for
//    its timer and never as a part of a command (it masks it with EF). In MAME
//    this bit comes from the command, so the notes hang. Which line is on it is
//    worked out from the tunes: ten changes make one step, and with the slowest
//    line, 293 Hz, a step is 17 ms. Sound 23, whose envelope would jump to full
//    volume after 114 ms, then ends after 102 ms.
//  * A write to 6000-6FFF puts six address lines in a latch. They switch
//    capacitors of 47 nF and 330 nF to the three outputs of the chip.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The sound processor runs at 1.5 MHz, from the schematic of Jack the Giantkiller; this
// differs from MAME, which has 3 MHz.
//
// The timer's bits 1, 2 and 5 are open and read 1, from the schematic of Jack the Giantkiller;
// this differs from MAME, which reads 0.
//
// A write to 6000-6FFF switches the filter capacitors, from the schematic of Jack the
// Giantkiller; MAME does not model them.
module sound
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where a processor does something
`endif
	input             step, half,     // half cycles of 3 MHz
	input             reset_n,
	input             clear,
	input             as_mame,        // simulation: processor and timer as in MAME
	input             timer_a,        // Super Triv: the timer is on port A
	input             irq_ext, no_filter, real_timer, // simulation: interrupts from outside, no capacitors, the timer of port A also with as_mame
	input             simple_timer,   // simulation: the timer MAME uses for Joinem and Uncle Poo

	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input             cmd_wr,
	input       [7:0] cmd,

	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg slow = 0;                             // the processor gets every other step
always @(posedge clk) if (step & half) slow <= ~slow; else if (!reset_n) slow <= 0;
// 1.5 MHz: high for one cycle of 3 MHz, low for the next one
reg phase = 0, sstep = 0;
always @(posedge clk) if (!reset_n) phase <= 0; else if (step) phase <= ~phase;
wire s_step = step & (as_mame | phase);
reg  s_half = 0;
always @(posedge clk) if (!reset_n) s_half <= 0; else if (s_step) s_half <= ~s_half;
wire cen_p = s_step & (as_mame ? half : s_half);
wire cen_n = s_step & (as_mame ? ~half : ~s_half);
wire ce_ay = step & half & slow;

// ---------------------------------------------------------------- processor

wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;

`ifdef VERILATOR
reg       c_p = 1, c_n = 0, c_int = 1;
reg [7:0] c_din = 0;
always @(posedge cpu_clk) begin
	if (!reset_n) begin c_p <= 1; c_n <= 0; end
	else if (step) begin
		// enables of the next step
		if (as_mame) begin c_p <= ~half; c_n <= half; end
		else         begin c_p <= ~phase & s_half; c_n <= ~phase & ~s_half; end
	end
	{c_din, c_int} <= {din, ~irq};
end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n, c_int = ~irq;
wire [7:0] c_din = din;
`endif

T80pa cpu
(
	.RESET_n(reset_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(c_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(c_din), .DO(dout),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~mreq_n & ~wr_n, iow_now = ~iorq_n & ~wr_n;
reg  mwr_old = 0, iow_old = 0;
always @(posedge clk) {mwr_old, iow_old} <= {mwr_now, iow_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;
wire inta = ~m1_n & ~iorq_n;

wire sel_ram  = a[15:12] == 4'h4;
wire w_filter = mwr && a[15:12] == 4'h6;
wire w_data   = iow && a[7:6] == 2'b01;
wire w_addr   = iow && a[7:6] == 2'b10;

wire [7:0] rom_q, ram_q, ay_q;
always @(posedge clk) din <=
	inta    ? 8'hFF :
	~iorq_n ? (a[7:6] == 2'b01 ? ay_q : 8'h00) :
	a[15:13] == 0 ? rom_q : sel_ram ? ram_q : 8'h00;

reg [9:0] clr = 0;
always @(posedge clk) clr <= clear ? clr + 1'd1 : 10'd0;

dpram #(13) rom (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(), .b_addr(a[12:0]), .b_dout(rom_q));
dpram #(10) ram (.clk(clk), .a_addr(clear ? clr : a[9:0]), .a_din(clear ? 8'h00 : dout), .a_we(clear | (mwr & sel_ram)), .a_dout(ram_q), .b_addr(10'd0), .b_dout());

// ---------------------------------------------------------------- command and timer

wire own_irq = ~irq_ext;
reg [7:0] latch = 0;
always @(posedge clk) begin
	if (cmd_wr) begin latch <= cmd; if (own_irq) irq <= 1; end
	else if (inta) irq <= 0;
	if (!reset_n) begin latch <= 0; irq <= 0; end
end

reg [9:0] div = 0;                        // cycles of 3 MHz, bit 9 is the slowest output of the 74LS393
reg [2:0] five = 0;                       // 74LS90: QD QC QB
reg       two  = 0;                       // QA
always @(posedge clk) begin
	if (step & half) begin
		div <= div + 1'd1;
		if (&div) begin
			five <= (five == 3'd4) ? 3'd0 : five + 1'd1;
			if (five == 3'd4) two <= ~two;
		end
	end
	if (!reset_n) begin div <= 0; five <= 0; two <= 0; end
end
reg [12:0] cyc = 0;
always @(posedge clk) if (step & half & reset_n) cyc <= cyc + 1'd1;

wire [7:0] timer = (as_mame & simple_timer) ? cyc[12:5] :
                   as_mame ? {two, five[2], 1'b0, div[9], five[1], 3'b000} :
                             {two, five[2], 1'b1, div[9], five[1], 3'b110};

// ---------------------------------------------------------------- sound chip

wire [3:0] lev[0:2];
ay8910 ay
(
	.clk(clk), .ce(ce_ay), .reset(~reset_n), .wr_addr(w_addr), .wr_data(w_data), .din(dout), .dout(ay_q),
	.port_a({latch[7:5], (timer_a & (~as_mame | real_timer)) ? two : latch[4], latch[3:0]}), .port_b(timer), .lev_a(lev[0]), .lev_b(lev[1]), .lev_c(lev[2])
);

// measured levels of an AY-3-8910 output with 1 kOhm, 8191 is the loudest
function [12:0] volt(input [3:0] l);
	case (l)
		 0: volt = 13'd0;    1: volt = 13'd111;  2: volt = 13'd145;  3: volt = 13'd189;
		 4: volt = 13'd257;  5: volt = 13'd357;  6: volt = 13'd479;  7: volt = 13'd780;
		 8: volt = 13'd962;  9: volt = 13'd1576; 10: volt = 13'd2181; 11: volt = 13'd2897;
		12: volt = 13'd3871; 13: volt = 13'd4904; 14: volt = 13'd6491; 15: volt = 13'd8191;
	endcase
endfunction

// ---------------------------------------------------------------- capacitors

// {47 nF, 330 nF}: channel A by address lines 7 and 6, B by 9 and 8, C by 11 and 10
reg [5:0] filt = 0;
always @(posedge clk) if (!reset_n) filt <= 0; else if (w_filter) filt <= a[11:6];

// One after the other at 1.5 MHz: y += (x - y) * k / 65536
// for 1 kOhm to the chip and 4.7 kOhm to the amplifier, together 825 ohm
reg  [2:0] st = 0;
reg  [1:0] ch = 0;
reg [22:0] y[0:2];                        // 13.10
reg signed [23:0] diff;
reg [16:0] k;
reg signed [41:0] prod;
reg [14:0] sum = 0;
wire [22:0] y_new = y[ch] + prod[38:16];
wire [1:0] fs = no_filter ? 2'd0 : filt[ch*2 +: 2];

always @(posedge clk) begin
	case (st)
		0: if (ce_ay) begin st <= 1; ch <= 0; sum <= 0; end
		1: begin
			diff <= $signed({1'b0, volt(lev[ch]), 10'd0}) - $signed({1'b0, y[ch]});
			k    <= fs == 0 ? 17'd65536 : fs == 1 ? 17'd160 : fs == 2 ? 17'd1117 : 17'd140;
			st   <= 2;
		end
		2: begin prod <= diff * $signed({1'b0, k}); st <= 3; end
		3: begin
			y[ch] <= y_new;
			sum   <= sum + y_new[22:10];
			ch    <= ch + 1'd1;
			st    <= ch == 2 ? 3'd4 : 3'd1;
		end
		default: begin audio <= {1'b0, sum}; st <= 0; end
	endcase
	if (!reset_n) begin y[0] <= 0; y[1] <= 0; y[2] <= 0; end
end

endmodule
