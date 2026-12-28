//============================================================================
//  Alpha Denshi ALPHA-8303 / 8304 / 8505 protection chip
//
//  The chip is a Hitachi HD44801 microcontroller. It runs a small program that
//  the 68000 puts in the 1 KB RAM shared by both. Wiring from MAME's alpha8201
//  (BSD-3-Clause, hap).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module alpha8201
(
	input             clk,
	input             cen,          // microcontroller machine cycle
	input             rst,

	input             start,        // to INT0
	input             bus,          // 1: the RAM is on the microcontroller's side

	input       [9:0] m_addr,       // 68000 side
	input       [7:0] m_din,
	input             m_we,
	output      [7:0] m_dout,

	input             rom_wr,
	input      [12:0] rom_waddr,
	input       [7:0] rom_wdata
);

wire [11:0] ra;
reg   [7:0] rom_lo[0:4095];
reg   [1:0] rom_hi[0:4095];
reg   [9:0] rq;
always @(posedge clk) begin
	if (rom_wr & ~rom_waddr[0]) rom_lo[rom_waddr[12:1]] <= rom_wdata;
	if (rom_wr &  rom_waddr[0]) rom_hi[rom_waddr[12:1]] <= rom_wdata[1:0];
	rq <= {rom_hi[ra], rom_lo[ra]};
end

wire [15:0] d;
wire  [3:0] r0, r1, r2, r3;
wire  [9:0] c_addr = {d[1:0], r2, r3};
wire        c_we   = bus & (d[3:2] == 2'b11);
wire        c_rd   = bus & ~d[2];
wire  [7:0] c_q;

ram2p #(10) ram
(
	.clk(clk), .a_addr(m_addr), .a_din(m_din), .a_we(m_we), .a_dout(m_dout),
	.b_addr(c_addr), .b_din({r0, r1}), .b_we(c_we), .b_dout(c_q)
);

hmcs40 mcu
(
	.clk(clk), .cen(cen), .rst(rst),
	.rom_addr(ra), .rom_data(rq),
	.int0(start), .int1(1'b0),
	.r0_in(c_rd ? c_q[7:4] : 4'd0), .r1_in(c_rd ? c_q[3:0] : 4'd0),
	.d_out(d), .r0_out(r0), .r1_out(r1), .r2_out(r2), .r3_out(r3)
);

endmodule
