//============================================================================
//  SDRAM with the loading of the ROM image: the first D0000 bytes go there
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module loader
(
	input             clk,
	input             init,
	output            ready,

	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input             rd,
	input      [18:0] rd_addr,
	output            rd_ack,
	output     [31:0] rd_q,
	output            rd_ok,

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

reg        wr = 0;
reg [19:0] wr_addr;
reg  [7:0] wr_data;
wire       wr_ack;
assign rom_wait = wr | ~ready;

always @(posedge clk) begin
	if (wr_ack) wr <= 0;
	if (rom_wr && !rom_addr[20] && rom_addr[19:16] < 4'hD) begin
		wr <= 1; wr_addr <= rom_addr[19:0]; wr_data <= rom_data;
	end
end

sdram sdram (.*);

endmodule
