// board and controls together, for pause.cpp: buttons as they come from the MiSTer
module game #(parameter FAST = 1)
(
	input clk, reset, pause, input [31:0] joy, input [7:0] sw2, input rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	output held, output [15:0] audio, output ce_pix, output [7:0] r, g, b, output hblank, vblank, hsync, vsync
);
wire [3:0] track_h, track_v; wire [5:0] sys_n;
controls #(FAST) controls(.clk(clk), .joy1(joy), .joy2(0), .ana1(0), .ana2(0), .mouse(0), .ball_speed(0), .pad_speed(0), .test_sw(0), .held(held),
	.track_h(track_h), .track_v(track_v), .sys_n(sys_n), .pause());
board #(FAST) board(.clk(clk), .reset(reset), .pause(pause), .held(held), .as_mame(1'b0), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.sw1(0), .sw2(sw2), .sys_n(sys_n), .track_h(track_h), .track_v(track_v), .track_2(), .led(), .coin_count(), .nv_hold(0), .nv_wr(0), .nv_addr(0), .nv_din(0), .nv_dout(), .nv_change(),
	.flip(0), .softer(0), .h_adj(0), .v_adj(0), .ce_pix(ce_pix), .r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio));
endmodule
