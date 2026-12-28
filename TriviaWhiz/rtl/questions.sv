//============================================================================
//  Merit CRT-205 question board: 10 ROM sockets behind an address latch
//
//  The latch is loaded with the low half of the address bus, the data is not
//  used: 4C00 socket, 5400 low part, 5800 high part. Reading 4C00 gives the
//  byte. The low 4 bits of each part come in reverse order, and those of the
//  low and high part are moved by a key that belongs to the edition (PROM on
//  the question board).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module questions
(
	input             clk,
	input       [3:0] key,

	input             rom_wr,      // 10 x 32 KB
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] a,
	input             wr_socket, wr_low, wr_high,
	output      [7:0] q
);

function [7:0] turn(input [7:0] x); turn = {x[7:4], x[0], x[1], x[2], x[3]}; endfunction

wire [3:0] moved = a[3:0] - key;
reg  [7:0] socket = 0;
reg [15:0] addr = 0;
always @(posedge clk) begin
	if (wr_socket) socket     <= turn(a);
	if (wr_low)    addr[7:0]  <= turn({a[7:4], moved});
	if (wr_high)   addr[15:8] <= turn({a[7:4], moved});
end

reg [3:0] n;
reg       ok;
always_comb begin
	n  = {1'b0, socket[2:0]};
	ok = 1;
	case (socket)
		8'h30, 8'h31, 8'h32, 8'h33, 8'h34, 8'h35, 8'h36, 8'h37: ;
		8'h28:   n = 4'd8;
		8'h18:   n = 4'd9;
		default: ok = 0;
	endcase
end

reg [7:0] mem[0:327679];
reg [7:0] d;
reg       hit = 0;
always @(posedge clk) begin
	if (rom_wr) mem[rom_addr] <= rom_data;
	d   <= mem[{n, addr[14:0]}];
	hit <= ok && addr[15];         // the 32 KB ROMs answer in the upper half of a socket
end
assign q = hit ? d : 8'hFF;

endmodule
