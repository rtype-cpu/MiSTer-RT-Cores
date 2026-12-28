// raw = 1: steer, pedal and gear come from the script. raw = 0: through the MiSTer controls
module top
(
	input clk, input c_clk, input f_clk, input s_clk, output c_step, input reset, input pause, input as_mame, input rom_wr, input [13:0] rom_addr, input [7:0] rom_data, input [7:0] dsw,
	input raw, input [5:0] steer, input [4:0] pedal, input gear_in, input coin, input tilt,
	input [31:0] joy, input [15:0] stick_l, input [15:0] stick_r, input [7:0] paddle, input [8:0] spinner, input [24:0] mouse, input direct,
	input panel_on, input flip, input pastel, input [3:0] h_adj, input [3:0] v_adj, input [1:0] shorter,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
wire [5:0] wc; wire [4:0] pc; wire g, frame_tick;
controls controls (.clk(clk), .reset(reset), .tick(frame_tick), .joy(joy), .stick_l(stick_l), .stick_r(stick_r), .paddle(paddle), .spinner(spinner), .mouse(mouse),
	.stick_direct(direct), .steer_speed(2'd0), .steer_rev(1'b0), .start_high(1'b0), .wheel_code(wc), .pedal_code(pc), .gear(g));
wire [5:0] p6 = {1'b0, pedal} + 6'd2;
wire [5:0] pg = ~(p6 ^ (p6 >> 1));
wire [5:0] wheel_code = raw ? ~(steer ^ (steer >> 1)) : wc;
wire [4:0] pedal_code = raw ? pg[4:0] : pc;
wire       gear = raw ? gear_in : g;
board board (.*);
endmodule
