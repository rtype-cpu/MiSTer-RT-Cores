//============================================================================
//  The program chips in the SDRAM: two bytes are read when the processor
//  starts a read, the last ones are kept
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module rom_store
(
	input             clk, init,
	output            ready,

	input             wr,           // one clock
	input      [20:0] wr_addr,
	input       [7:0] wr_data,
	output            wr_wait,

	input      [20:0] a,
	input             rd,
	output      [7:0] q,
	output            late,         // not there yet

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

reg        w = 0;
reg [20:0] wa;
reg  [7:0] wd;
wire       w_ok, r_ok;
wire [15:0] r_q;
reg [19:0] ra, ka;                  // word asked for, word kept
reg [15:0] kq;
reg        r = 0, kept = 0;
wire       have = kept && ka == a[20:1];

assign wr_wait = w | wr;
assign q       = a[0] ? kq[15:8] : kq[7:0];
assign late    = rd & ~have;

always @(posedge clk) begin
	if (wr) begin w <= 1; wa <= wr_addr; wd <= wr_data; kept <= 0; end
	else if (w_ok) w <= 0;
	if (!r) begin
		if (rd && !have && !w && !wr) begin r <= 1; ra <= a[20:1]; end
	end
	else if (r_ok) begin r <= 0; ka <= ra; kq <= r_q; kept <= 1; end
	if (init) begin w <= 0; r <= 0; kept <= 0; end
end

sdram sdram
(
	.clk(clk), .init(init), .ready(ready),
	.rd(r), .rd_addr({1'b0, ra}), .rd_q(r_q), .rd_ok(r_ok),
	.wr(w), .wr_addr({1'b0, wa}), .wr_data(wd), .wr_ok(w_ok),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);
endmodule
