//============================================================================
//  Splits the file made by the .mra
//    00000 programs, text, colours: to the board's block memories
//    26000 sprites, 66000 background: to the SDRAM
//  Each picture ROM holds one of the four planes. The four bytes that belong
//  together go into two words next to each other.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module loader
(
	input             wr,
	input      [19:0] addr,

	output            rom_wr,
	output     [17:0] rom_a,
	output            gfx_wr,
	output     [17:0] gfx_a,        // {background, tile byte, high word}
	output            gfx_hi        // byte in the word
);

wire [19:0] g = addr - 20'h26000;
assign rom_wr = wr && (addr < 20'h26000);
assign rom_a  = addr[17:0];
assign gfx_wr = wr && (addr >= 20'h26000) && !g[19];
assign gfx_a  = {g[18], g[15:0], g[17]};
assign gfx_hi = g[16];

endmodule
