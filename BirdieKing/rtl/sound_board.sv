//============================================================================
//  Birdie King sound board: Z80 at 3 MHz, two AY-3-8910 at 1.5 MHz, DAC
//
//  0000-2FFF ROM, 4000-43FF RAM, 4400-4403 sound chips, 4800 command from the
//  main CPU, 4802 NMI on (write) or off (read)
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The sound processor waits for the sound chips, from the schematics of the sound board; MAME
// does not model this.
module sound_board #(parameter MAME_TIMING = 0)
(
	input             clk,         // 48 MHz
	input             reset,
	input             cen_p,       // 3 MHz, two phases
	input             cen_n,
	input             cen_1m5,

	input             cmd_wr,
	input       [7:0] cmd,         // as the main CPU writes it
	input             mute,
	input             stop,
	input             raw,

	output     [13:0] rom_addr,
	input       [7:0] rom_data,

	output     [15:0] audio
);

wire [15:0] a;
wire  [7:0] dout;
wire        mreq_n, iorq_n, rd_n, wr_n, m1_n, rfsh_n;

wire mem     = ~mreq_n & rfsh_n;
wire rom_cs  = mem & (a[15:14] == 2'b00) & (a[13:12] != 2'b11);
wire ram_cs  = mem & (a[15:10] == 6'b010000);
wire ay_cs   = mem & (a[15:10] == 6'b010001);
wire io_cs   = mem & (a[15:10] == 6'b010010);

// ---------------------------------------------------------------- command latch, NMI
reg  [7:0] latch;
reg        pending, nmi_on;
wire       latch_rd = io_cs & ~rd_n & ~a[1];
always @(posedge clk) begin
	if (latch_rd) pending <= 0;
	if (io_cs & a[1] & ~rd_n) nmi_on <= 0;
	if (io_cs & a[1] & ~wr_n) nmi_on <= 1;
	if (cmd_wr) begin
		latch   <= {cmd[0], cmd[1], cmd[2], cmd[3], cmd[4], cmd[5], cmd[6], cmd[7]};
		pending <= 1;
	end
	if (reset) {pending, nmi_on} <= 0;
end

// ---------------------------------------------------------------- 1.5 MHz / 40960 = 36.62 Hz
reg [15:0] div;
reg        int_n;
always @(posedge clk) begin
	if (cen_1m5) begin
		div <= div + 1'd1;
		if (div == 16'd40959) begin
			div   <= 0;
			int_n <= 0;
		end
	end
	if (~m1_n & ~iorq_n) int_n <= 1;
	if (reset) begin
		div   <= 0;
		int_n <= 1;
	end
end

// ---------------------------------------------------------------- one wait state for the sound chips
reg waited;
always @(posedge clk) begin
	if (!ay_cs) waited <= 0;
	else if (cen_n) waited <= 1;
end
wire wait_n = MAME_TIMING || !ay_cs || waited;

// ---------------------------------------------------------------- memory
wire [7:0] ram_q;
dpram #(10) ram
(
	.clk(clk),
	.a_addr(a[9:0]), .a_din(dout), .a_we(ram_cs & ~wr_n), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);
assign rom_addr = a[13:0];

wire [7:0] ay1_q, ay2_q;
reg  [7:0] din;
always @(*) begin
	din = 8'hFF;
	if (rom_cs)          din = rom_data;
	if (ram_cs)          din = ram_q;
	if (ay_cs)           din = a[1] ? ay2_q : ay1_q;
	if (io_cs & ~a[1])   din = latch;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(wait_n), .INT_n(int_n), .NMI_n(~(pending & nmi_on)), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(rfsh_n),
	.HALT_n(), .BUSAK_n(), .OUT0(1'b0), .A(a), .DI(din), .DO(dout),
	.R800_mode(1'b0), .REG(), .DIRSet(1'b0), .DIR(212'd0)
);

// ---------------------------------------------------------------- sound chips
wire       ay_wr = ay_cs & ~wr_n;
wire       ay_rd = ay_cs & ~rd_n & a[0];
wire [9:0] snd1, snd2;
wire [7:0] ay1_a, ay1_b, ay2_a, ay2_b;
wire       ay1_aoe, ay1_boe, ay2_aoe, ay2_boe;
wire [7:0] ay1_pa = ay1_aoe ? ay1_a : 8'hFF;
wire [7:0] ay1_pb = ay1_boe ? ay1_b : 8'hFF;
wire [7:0] ay2_pa = ay2_aoe ? ay2_a : 8'hFF;
wire [7:0] ay2_pb = ay2_boe ? ay2_b : 8'hFF;

jt49_bus #(.MUTE_NULL_PERIOD(0)) ay1       // period 0 sounds like period 1
(
	.rst_n(~reset), .clk(clk), .clk_en(cen_1m5),
	.bdir(ay_wr & ~a[1]), .bc1((ay_wr & ~a[1] & ~a[0]) | (ay_rd & ~a[1])), .din(dout), .sel(1'b1), .dout(ay1_q),
	.sound(snd1), .A(), .B(), .C(), .sample(),
	.IOA_in(ay1_pa), .IOA_out(ay1_a), .IOA_oe(ay1_aoe), .IOB_in(ay1_pb), .IOB_out(ay1_b), .IOB_oe(ay1_boe)
);

jt49_bus #(.MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(~reset), .clk(clk), .clk_en(cen_1m5),
	.bdir(ay_wr & a[1]), .bc1((ay_wr & a[1] & ~a[0]) | (ay_rd & a[1])), .din(dout), .sel(1'b1), .dout(ay2_q),
	.sound(snd2), .A(), .B(), .C(), .sample(),
	.IOA_in(ay2_pa), .IOA_out(ay2_a), .IOA_oe(ay2_aoe), .IOB_in(ay2_pb), .IOB_out(ay2_b), .IOB_oe(ay2_boe)
);

analog analog
(
	.clk(clk), .reset(reset), .raw(raw), .mute(mute), .stop(stop),
	.ay1(snd1), .ay2(snd2), .ay1_pa(ay1_pa), .ay1_pb(ay1_pb), .ay2_pa(ay2_pa), .ay2_pb(ay2_pb),
	.audio(audio)
);

endmodule
