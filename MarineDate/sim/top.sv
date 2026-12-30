// Board and controls together, as in the MiSTer core
module top
(
	input clk, reset, pause, mame, fast, turn, round, rom_wr, use_joy,
	input [7:0] dsw1, dsw2, sys, input [31:0] ball, input [31:0] joy_0, joy_1, input [15:0] ana_0, ana_1, input [24:0] mouse,
	input [1:0] stick_speed, ball_speed, input [3:0] h_adj, v_adj, input [1:0] shorter,
	input [15:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb
);
wire [7:0] c_sys; wire [31:0] c_ball; wire frame, paused;
controls controls (.clk(clk), .reset(reset), .frame(frame & ~paused), .joy_0(joy_0), .joy_1(joy_1), .ana_0(ana_0), .ana_1(ana_1), .mouse(mouse),
	.stick_speed(stick_speed), .ball_speed(ball_speed), .cocktail(~dsw2[3]), .sys(c_sys), .ball(c_ball), .pause());
marinedt_board board (.*, .sys(use_joy ? c_sys : sys), .ball(use_joy ? c_ball : ball), .ce_dot(), .bgm(), .sfx());
endmodule
