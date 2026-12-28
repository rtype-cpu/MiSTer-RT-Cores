// Board and controls together, as in the MiSTer core.
//
// MAME = 1 gives the timing that MAME has for this game, for the comparison:
// 60 Hz, 256 x 256 with 48 blank lines and no blank columns, 25000 CPU clocks
// per picture at 1.5 MHz. One pixel is 2 clocks, clk would be 7.86432 MHz.
module top #(parameter MAME = 0)
(
	input clk, reset, pause, cpu_slow, rom_wr, flip,
	input [6:0] dsw, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [12:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio
);
wire [7:0] inputs;
controls controls (.joy_0(joy_0), .joy_1(joy_1), .inputs(inputs), .pause());
// for the comparison with MAME the test program itself stops the CPU at a picture
wire pause_run, pause_now = MAME ? pause : pause_run;
pause_sync pause_sync (.clk(clk), .vblank(vblank), .pause_in(pause), .pause(pause_run));
safarir_board #(
	.PIX(MAME ? 2 : 8), .H_TOTAL(MAME ? 256 : 352), .HS_START(MAME ? 200 : 292),
	.CPU_MOD(MAME ? 24576 : 44), .CPU_ADD_2M(MAME ? 12500 : 4), .CPU_ADD_1M5(MAME ? 9375 : 3)
) board (.pause(pause_now), .*);
endmodule
