//============================================================================
//  Submarine sound: Z80A and two AY-3-8910
//
//  The board has an 18.432 MHz and a 16 MHz crystal. The note table of the
//  sound program (0365) is in tune, C2 to B7 with A4 = 440 Hz, when the
//  AY-3-8910s run at 2 MHz = 16 MHz / 8, so the sound side runs from the
//  16 MHz crystal here and the Z80A at 4 MHz. MAME uses 1.536 and 3.072 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,         // 49.152 MHz
	input             reset,
	input             ce_p,        // processor clock
	input             ce_n,
	input             ce_ay,
	input             nmi_tick,    // twice per picture

	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] cmd,         // from the main processor
	input             cmd_wr,
	output reg  [7:0] reply = 0,

	output reg [15:0] audio
);

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         nmi_en = 0, nmi = 0, pending = 0;
reg   [7:0] latch = 0;

wire  [7:0] rom_q, ram_q, ay1_q, ay2_q;
wire        io_rd  = ~iorq_n & ~rd_n & m1_n;
wire        io_wr  = ~iorq_n & ~wr_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        cs_latch = (a[7:6] == 2'd0);
wire        cs_ay1   = (a[7:6] == 2'd1);
wire        cs_ay2   = (a[7:6] == 2'd2);

wire  [7:0] din = io_rd ? (cs_latch ? latch : cs_ay1 ? ay1_q : cs_ay2 ? ay2_q : 8'hFF)
                        : (a[15:14] == 0) ? rom_q
                        : (a[15:13] == 3'b010) ? ram_q : 8'hFF;

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~pending), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(13) prg (.clk(clk), .we(rom_wr), .waddr(rom_addr), .din(rom_data), .addr(a[12:0]), .dout(rom_q));

wire [7:0] unused;
dpram #(11) ram (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(mem_wr & (a[15:13] == 3'b010)), .a_dout(ram_q),
	.b_addr(11'd0), .b_dout(unused));

reg latch_rd_old = 0;
wire latch_rd = io_rd & cs_latch;
always @(posedge clk) begin
	latch_rd_old <= latch_rd;
	if (latch_rd_old & ~latch_rd) pending <= 0;
	if (cmd_wr) begin latch <= cmd; pending <= 1; end
	if (io_wr & cs_latch) reply <= dout;

	if (mem_wr & (a[15:13] == 3'b011)) nmi_en <= dout[0];
	if (nmi_tick) nmi <= 1;
	if (~nmi_en) nmi <= 0;

	if (reset) begin
		pending <= 0; latch <= 0; reply <= 0; nmi_en <= 0; nmi <= 0;
	end
end

////////////////////   AY-3-8910   ////////////////////

reg [3:0] reg1 = 0, reg2 = 0;
always @(posedge clk) begin
	if (io_wr & cs_ay1 & ~a[0]) reg1 <= dout[3:0];
	if (io_wr & cs_ay2 & ~a[0]) reg2 <= dout[3:0];
end

// Port B of the second chip goes to something on the board that is not known.
// The program sets its bits 0 to 2 with some of the effects.
// COMP 7: levels and envelope of the AY-3-8910 with 1 kOhm, as in MAME; the resistors
// on the board are not known. Period 0 plays like period 1, the program does use it.
wire [9:0] snd1, snd2;
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(~reset), .clk(clk), .clk_en(ce_ay), .addr(reg1), .cs_n(~cs_ay1), .wr_n(~(io_wr & a[0])), .din(dout),
	.sel(1'b1), .dout(ay1_q), .sound(snd1), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(~reset), .clk(clk), .clk_en(ce_ay), .addr(reg2), .cs_n(~cs_ay2), .wr_n(~(io_wr & a[0])), .din(dout),
	.sel(1'b1), .dout(ay2_q), .sound(snd2), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// Both chips at full volume are never used together; the top bit only limits.
wire [10:0] mix = {1'b0, snd1} + {1'b0, snd2};
always @(posedge clk) audio <= mix[10] ? 16'hFFFF : {mix[9:0], 6'd0};

endmodule
