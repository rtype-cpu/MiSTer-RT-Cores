//============================================================================
//  Taito Halley's Comet board: sound. Z80 and three YM2149
//
//  A fourth YM2149 sits next to the main processor. Its place in the memory is
//  not known and the game does not seem to use it, so it is left out.
//
//  Mixed and filtered as on Taito's schematic of the sound board (W51 00038A), which MAME
//  does not do: there all nine voices are equally loud and nothing is filtered. On the
//  board each YM2149 has its own amplifier (LM3900, 5 V), 1.45, 2.5 and 12.2 times. The
//  loud one comes after a filter with two capacitors that the program switches in with
//  bits 0 and 1 of port A: without them it cuts above 2.2 kHz, with 0.1 and 0.22 uF it
//  rings at 141, 95 or 79 Hz. The schematic also shows a flip-flop (IC14) that makes the
//  Z80 wait one clock for each access to the YM2149s.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_board
(
	input             clk,          // 39.936 MHz
	input             reset,
	input             run,

	// ROM outside, in place at latest 18 clocks after rom_rd
	output reg [15:0] rom_a,
	output reg        rom_rd,
	input       [7:0] rom_q,

	input             command_wr,
	input       [7:0] command,

	output signed [15:0] audio
);

// 6 MHz out of 39.936 MHz: 125 / 832
reg  [9:0] frac = 0;
reg        ce6 = 0;
always @(posedge clk) begin
	ce6 <= 0;
	if (run) begin
		if (frac >= 10'd707) begin frac <= frac - 10'd707; ce6 <= 1; end
		else frac <= frac + 10'd125;
	end
end
reg  [1:0] div = 0;
always @(posedge clk) if (ce6) div <= div + 1'd1;
wire ce_p  = ce6 & ~div[0];
wire ce_n  = ce6 &  div[0];
wire ce_ay = ce6 & (div == 0);      // 1.5 MHz

reg rst_n = 0;
always @(posedge clk) rst_n <= ~reset;

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         int_n = 1, nmi_n = 1;
reg         waited = 0;
wire        ay_any = !mreq_n && (a[15:11] == 5'b01001);
always @(posedge clk) if (ce_n) waited <= ay_any;
T80pa cpu
(
	.RESET_n(rst_n), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(~(ay_any & ~waited)), .INT_n(int_n), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(a), .DI(cpu_di), .DO(cpu_do)
);

// 6 MHz / 4 / 16 / 16 / 10 / 16 = 36.62 Hz
reg [17:0] tick = 0;
reg  [7:0] latch = 0;
reg  [6:0] nmi_cnt = 0;
reg        waiting = 0;             // a command that the program has not been told of
wire [7:0] port_a[0:2];             // bits 0 and 1 of the third one switch its filter
wire [7:0] port_b[0:2];             // bit 0 of the third one holds the interrupt back
always @(posedge clk) begin
	if (ce6) begin
		if (tick == 18'd163839) begin tick <= 0; int_n <= 0; end
		else tick <= tick + 1'd1;
	end
	if (!m1_n && !iorq_n) int_n <= 1;
	if (command_wr) begin latch <= command; waiting <= 1; end
	else if (waiting && !port_b[2][0]) begin waiting <= 0; nmi_cnt <= '1; end
	else if (ce6 && nmi_cnt != 0) nmi_cnt <= nmi_cnt - 1'd1;
	// long enough for the processor, short enough for the next command
	nmi_n <= !(nmi_cnt > 7'd100);
	if (!rst_n) begin int_n <= 1; nmi_cnt <= 0; waiting <= 0; latch <= 0; tick <= 0; end
end

wire [7:0] ram_q;
wire       wr = !mreq_n && !wr_n;
// Asked for as soon as the address changes, that is half a clock before MREQ
always @(posedge clk) begin
	rom_a  <= a;
	rom_rd <= (a != rom_a) && !a[15:14];
end
sdpram #(11, 8) ram (.clk(clk), .we(wr && a[15:11] == 5'b01000), .wa(a[10:0]), .wd(cpu_do), .ra(a[10:0]), .rd(ram_q));

// 4800-4805: address and data of the three
wire       ay_cs = ay_any && (a[2:1] != 2'd3);
wire [7:0] ay_q[0:2];
wire [7:0] lev[0:8];
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : ay
	wire sel = ay_cs && (a[2:1] == i);
	// The measured levels of the YM2149. Period 0 sounds like period 1.
	jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) chip
	(
		.rst_n(rst_n), .clk(clk), .clk_en(ce_ay),
		.bdir(sel & !wr_n), .bc1(sel & (wr_n ? (a[0] & !rd_n) : ~a[0])), .din(cpu_do),
		.sel(1'b1), .dout(ay_q[i]), .sound(), .A(lev[i*3]), .B(lev[i*3+1]), .C(lev[i*3+2]), .sample(),
		.IOA_in(8'hFF), .IOA_out(port_a[i]), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(port_b[i]), .IOB_oe()
	);
end endgenerate

always @(posedge clk)
	cpu_di <= !a[15:14]             ? rom_q :
	          (a[15:11] == 5'b01000) ? ram_q :
	          (a[15:11] == 5'b01001) ? ((a[2:1] == 3) ? 8'hFF : ay_q[a[2:1]]) :
	          (a == 16'h5000)        ? latch : 8'hFF;

wire [71:0] voices;
generate for (i = 0; i < 9; i = i + 1) begin : pack
	assign voices[i*8 +: 8] = lev[i];
end endgenerate
sound_mix mix (.clk(clk), .reset(~rst_n), .ce_ay(ce_ay), .voices(voices), .caps(port_a[2][1:0]), .audio(audio));

endmodule
