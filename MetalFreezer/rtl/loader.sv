//============================================================================
//  Splits the file made by the .mra
//    00000-3FFFF programs and songs, see board.sv
//    40000-BFFFF pictures, into the SDRAM two bytes at a time
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module loader
(
	input             clk,
	input             wr,
	input      [19:0] addr,
	input       [7:0] data,

	output            rom_wr,
	output reg        gfx_wr = 0,
	output reg [17:0] gfx_a,
	output reg [15:0] gfx_d        // first byte in the high half
);

assign rom_wr = wr && (addr[19:18] == 2'd0);
always @(posedge clk) begin
	gfx_wr <= 0;
	if (wr && addr[19:18] != 2'd0) begin
		gfx_d <= {gfx_d[7:0], data};
		if (addr[0]) begin gfx_wr <= 1; gfx_a <= {~addr[18], addr[17:1]}; end
	end
end

endmodule
