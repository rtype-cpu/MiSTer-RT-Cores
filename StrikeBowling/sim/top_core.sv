// The core as it is built, with its own clocks.sv, controls.sv and pause: all of
// Arcade-StrikeBowling.sv except hps_io and the picture rotation for HDMI. direct=1 takes
// the board's inputs from the test bench instead of controls.sv. OLD: the core before the
// pause was tied to one place of the picture.
module top_core
(
	input clk, reset, pause_ask, freeze, direct, osd_flip, wide, rom_wr,
	input [7:0] in0_d, in1_d, x_d, y_d, dsw0, dsw1, input [3:0] h_adj, v_adj,
	input [15:0] joy, stick, input [24:0] mouse,
	input [14:0] rom_addr, input [7:0] rom_data,
	output hblank, vblank, hsync, vsync, output [23:0] rgb, output [9:0] audio,
	output ce_pix, output paused,
	output a_ce, a_hs, a_vs, a_de, output [23:0] a_rgb
);
wire cpu_f1, cpu_f2, ce_ay, pause_btn;
wire [7:0] system, sounds, in0_c, in1_c, x_c, y_c;
reg vblank_old;
always @(posedge clk) vblank_old <= vblank;
wire frame = vblank & ~vblank_old;
`ifdef OLD
wire pause = pause_ask & ~reset;
`else
wire hold_point;
reg pause = 0;
always @(posedge clk) begin
	if (hold_point) pause <= pause_ask;
	if (reset) pause <= 0;
end
`endif
assign paused = pause;
clocks clocks (.clk(clk), .pause(pause | freeze), .ce_pix(ce_pix), .cpu_f1(cpu_f1), .cpu_f2(cpu_f2), .ce_ay(ce_ay));
controls controls
(
`ifndef OLD
	.hold(pause),
`endif
	.clk(clk), .frame(frame), .reset(reset), .joy_0(joy), .joy_1(16'd0), .stick_0(stick), .stick_1(16'd0), .mouse(mouse),
	.speed(2'd0), .cocktail(~dsw1[0]), .player2(system[0]), .slot2(dsw1[1]), .coin_ok(system[2]),
	.in0(in0_c), .in1(in1_c), .ball_x(x_c), .ball_y(y_c), .pause(pause_btn)
);
wire [7:0] in0 = direct ? in0_d : in0_c, in1 = direct ? in1_d : in1_c, ball_x = direct ? x_d : x_c, ball_y = direct ? y_d : y_c;
strikebowling_board board (.*);
`ifdef ARCADE
wire [21:0] gamma_bus; assign gamma_bus[20:0] = 0;
wire a_clk; wire [1:0] a_sl;
arcade_video #(256, 24) arcade_video
(
	.clk_video(clk), .ce_pix(ce_pix), .RGB_in(rgb), .HBlank(hblank), .VBlank(vblank), .HSync(hsync), .VSync(vsync),
	.CLK_VIDEO(a_clk), .CE_PIXEL(a_ce), .VGA_R(a_rgb[23:16]), .VGA_G(a_rgb[15:8]), .VGA_B(a_rgb[7:0]),
	.VGA_HS(a_hs), .VGA_VS(a_vs), .VGA_DE(a_de), .VGA_SL(a_sl), .fx(3'd0), .forced_scandoubler(1'b0), .gamma_bus(gamma_bus)
);
`else
assign {a_ce, a_hs, a_vs, a_de, a_rgb} = 0;
`endif
endmodule
