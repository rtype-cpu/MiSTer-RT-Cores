//============================================================================
//  Splits the file made by the .mra
//    00000-0FFFF program, 10000-2FFFF pictures, 30000-33FFF sound program
//  The board has crossed address and data lines on the program ROMs.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module loader
(
	input             wr,
	input      [17:0] addr,
	input       [7:0] data,

	output            prog_wr,      // both programs, the sound one from 10000
	output     [16:0] prog_a,
	output      [7:0] prog_d,
	output            gfx_wr,
	output     [16:0] gfx_a
);

wire [15:0] s = addr[15:0];
wire main = (addr[17:16] == 0), snd = (addr[17:14] == 4'b1100);
assign prog_wr = wr && (main || snd);
assign gfx_wr  = wr && (addr[17:16] == 1 || addr[17:16] == 2);
assign prog_a  = snd ? {3'b100, s[13:0]} : {1'b0, s[15], s[14], s[13], s[12], s[11], s[10], s[1], s[2], s[3], s[5], s[6], s[7], s[4], s[0], s[9], s[8]};
assign prog_d  = snd ? data : {data[0], data[7], data[6], data[5], data[1], data[4], data[2], data[3]};
assign gfx_a = {addr[17], addr[15:0]};   // 1xxxx first half, 2xxxx second half

endmodule
