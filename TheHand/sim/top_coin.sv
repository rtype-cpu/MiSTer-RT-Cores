// Both gamepads, controls.sv and the board, as Arcade-TheHand.sv connects them.
module top_coin
(
	input clk, reset, rom_wr, input [15:0] rom_addr, input [7:0] rom_data, input [12:0] joy_0, joy_1,
	output [15:0] dbg_a, output [7:0] dbg_do, output dbg_we
);
wire [7:0] p1, p2, dsw;
controls controls (.clk(clk), .joy_0(joy_0), .joy_1(joy_1), .sw_a(8'hA0), .sw_b(8'h00), .p1(p1), .p2(p2), .dsw(dsw));
thehand_board board
(
	.clk(clk), .reset(reset), .pause(1'b0), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .p1(p1), .p2(p2), .dsw(dsw),
	.osd_flip(1'b0), .h_adj(4'd0), .v_adj(4'd0), .shorter(2'd0), .ce_pix(), .rgb(), .hblank(), .vblank(), .hsync(), .vsync(), .audio(),
	.dbg_a(dbg_a), .dbg_do(dbg_do), .dbg_we(dbg_we), .dbg_busy()
);
endmodule
