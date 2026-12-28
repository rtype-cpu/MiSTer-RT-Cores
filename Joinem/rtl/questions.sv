//============================================================================
//  Super Triv: question board, 10 ROMs of 32 KB behind C000-CFFF
//
//  The board only sees reads. C800-CBFF fills a table that moves the 16 bytes
//  of each row, CC00-CFFF chooses the ROM and the upper address, C000-C7FF
//  gives a byte. A10 chooses between the lower and the upper 8 sockets.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module questions
(
	input             clk,
	input             reset,

	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input             rd,          // one clock at the start of a read
	input      [11:0] a,
	output      [7:0] q
);

reg [3:0] move[0:15];
reg [2:0] num = 0;
reg [4:0] high = 0;
integer i;
always @(posedge clk) begin
	if (rd && a[11:10] == 2'b10) move[a[3:0]] <= a[7:4];
	if (rd && a[11:10] == 2'b11) {high, num}  <= a[7:0];
	if (reset) begin for (i = 0; i < 16; i = i + 1) move[i] <= 0; high <= 0; num <= 0; end
end

wire [3:0] socket = {a[10], num};
reg  [7:0] mem[0:327679];
reg  [7:0] d;
reg [18:0] ra;
reg        hit = 0, hit1 = 0, conf = 0, conf1 = 0;
always @(posedge clk) begin
	if (rom_wr) mem[rom_addr] <= rom_data;
	ra    <= {socket, high, a[9:4], move[a[3:0]]};
	hit1  <= socket < 4'd10;
	conf1 <= a[11];
	d     <= mem[ra];
	hit   <= hit1;
	conf  <= conf1;
end
assign q = conf ? 8'h00 : hit ? d : 8'hFF;

endmodule
