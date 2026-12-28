//============================================================================
//  ROM loader
//
//  The PROMs of the board are 4 bits wide. The MRA files send them in pairs,
//  low half first:
//    0000-3FFF  program, pairs      -> 0000-1FFF
//    4000-43FF  stamps, pairs       -> 2000-21FF
//    4400-441F  ball                -> 2200-221F
//  "bytes" is for the later board with 8-bit program ROMs: each byte is sent
//  twice.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module loader
(
	input             clk,
	input             bytes,
	input             wr,
	input      [14:0] addr,
	input       [7:0] data,
	output reg        rom_wr = 0,
	output reg [13:0] rom_addr,
	output reg  [7:0] rom_data
);

reg [7:0] first = 0;
wire program_area = (addr < 15'h4000);
wire pairs        = (addr < 15'h4400);

always @(posedge clk) begin
	rom_wr <= 0;
	if (wr && addr < 15'h4420) begin
		if (pairs) begin
			if (!addr[0]) first <= data;
			rom_wr   <= addr[0];
			rom_addr <= addr[14:1];
			rom_data <= (bytes && program_area) ? data : {data[3:0], first[3:0]};
		end
		else begin
			rom_wr   <= 1;
			rom_addr <= {9'b100010000, addr[4:0]};
			rom_data <= data;
		end
	end
end

endmodule
