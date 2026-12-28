// The board, with the ports set by the test bench or by the controls of the core
module top
(
	input clk, g_main, g_side, g_z80, g_ay, g_sn, reset, pause, lasso, hold, use_joy, flip,
	input rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	input [5:0] p1, p2, input [1:0] coin, start, input [31:0] joy_0, joy_1,
	input [7:0] dsw1, input [3:0] dsw2, input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [15:0] audio
);
wire [5:0] c1, c2; wire [1:0] cc, cs;
wire halted;
controls controls (.clk(clk), .reset(reset), .pause(halted), .lasso(lasso), .upright(dsw1[0]), .joy_0(joy_0), .joy_1(joy_1), .p1(c1), .p2(c2), .coin(cc), .start(cs), .pause_btn());
board board (.clk(clk), .reset(reset), .pause(pause), .paused(halted), .lasso(lasso), .hold(hold), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.p1(use_joy ? c1 : p1), .p2(use_joy ? c2 : p2), .coin(use_joy ? cc : coin), .start(use_joy ? cs : start), .dsw1(dsw1), .dsw2(dsw2), .flip(flip),
	.h_adj(h_adj), .v_adj(v_adj), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio));
endmodule
