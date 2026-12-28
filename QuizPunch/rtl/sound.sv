//============================================================================
//  Quiz Punch: sound board part, Z80 and YM2203, both at 4 MHz
//
//  Each command from the main Z80 gives an NMI, each picture an interrupt.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module quizpun_sound
(
	input             clk,
	input             cpu_clk, ym_clk, pre,  // the same as clk; in the simulation without its idle edges
	input             cen_p, cen_n,
	input             ce_ym,
	input             reset,
	input             mute,

	input             irq_set,      // once a picture
	input             cmd_wr,
	input       [7:0] cmd,

	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg   [7:0] din;
reg         irq = 0;
reg   [4:0] nmi = 0;
reg   [7:0] latch = 0;

wire       c_rst, c_p, c_n, c_irq, c_nmi, y_rst, y_ce;
wire [7:0] c_din;
hold #(15) cpu_in (.pre(pre), .d({reset, cen_p, cen_n, irq, nmi != 0, din, reset, ce_ym}), .q({c_rst, c_p, c_n, c_irq, c_nmi, c_din, y_rst, y_ce}));
T80pa cpu
(
	.RESET_n(~c_rst), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(~c_irq), .NMI_n(~c_nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(c_din), .DO(dout),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire io  = ~iorq_n & m1_n;
wire iow = io & ~wr_n;
wire mwr = ~mreq_n & ~wr_n;
reg  iow_l = 0, mwr_l = 0;
always @(posedge clk) {iow_l, mwr_l} <= {iow, mwr};
wire iow_p = iow & ~iow_l;
wire mwr_p = mwr & ~mwr_l;

wire ram_cs = &a[15:11];                                   // F800-FFFF
wire ym_cs  = io && a[7:1] == 7'h30;                       // 60, 61

wire [7:0] rom_q, ram_q, ym_q;
always @(posedge clk)
	if (~iorq_n) din <= ~m1_n ? 8'hFF : ym_cs ? ym_q : (a[7:0] == 8'h40) ? latch : 8'hFF;
	else         din <= ram_cs ? ram_q : rom_q;

// 56 KB are enough: nothing is above DFFF
rom #(16, 57344) prog (.clk(clk), .we(rom_wr && rom_addr[15:13] != 3'b111), .wa(rom_addr), .wd(rom_data), .a(a), .q(rom_q));
dpram #(11) ram (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(mwr_p & ram_cs), .a_dout(ram_q), .b_addr(11'd0), .b_dout());

always @(posedge clk) begin
	if (cen_p && nmi != 0) nmi <= nmi - 1'd1;
	if (cmd_wr) begin latch <= cmd ^ 8'h80; nmi <= 5'd8; end
	if (iow_p && a[7:0] == 8'h00) irq <= 0;
	if (irq_set) irq <= 1;
	if (reset) begin irq <= 0; nmi <= 0; latch <= 8'h80; end
end

wire        [9:0] psg;
wire signed [15:0] fm;
jt03 ym
(
	.rst(y_rst), .clk(ym_clk), .cen(y_ce), .din(dout), .addr(a[0]), .cs_n(~ym_cs), .wr_n(wr_n),
	.dout(ym_q), .irq_n(), .IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(), .psg_B(), .psg_C(), .fm_snd(fm), .psg_snd(psg), .snd(), .snd_sample(), .debug_view()
);

// The levels of the square waves are never negative: their mean is taken out with a slow average, then both are added
reg [22:0] avg = 0;                 // 13 bits below the point
reg  [3:0] dv  = 0;
always @(posedge clk) if (ce_ym) begin
	dv <= dv + 1'd1;
	if (dv == 0) avg <= avg + {13'd0, psg} - {13'd0, avg[22:13]};
end
wire signed [17:0] ps  = $signed({2'b00, psg, 6'd0}) - $signed({2'b00, avg[22:7]});
wire signed [17:0] mix = ps + {{2{fm[15]}}, fm};
always @(posedge clk) audio <= mute ? 16'sd0 : (mix > 18'sd32767) ? 16'sd32767 : (mix < -18'sd32768) ? 16'sh8000 : mix[15:0];

endmodule

// Program memory, written only while loading
module rom #(parameter AW = 10, SIZE = 1024)
(
	input               clk,
	input               we,
	input      [AW-1:0] wa,
	input         [7:0] wd,
	input      [AW-1:0] a,
	output reg    [7:0] q
);
reg [7:0] mem[0:SIZE-1] /* verilator public_flat_rw */;
always @(posedge clk) begin
	if (we) mem[wa] <= wd;
	q <= mem[a];
end
endmodule
