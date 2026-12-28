// raw = 1: steering, pedal and gear come from the test script. raw = 0: through the MiSTer controls
module top
(
	input clk, input c_clk, input d_clk, input cx_clk, input dx_clk, input f_clk, input s_clk, output c_step, output d_step, output cx_step, output dx_step, input i_reset, input i_pause, input i_as_mame, input i_mame_night,
	input i_rom_wr, input [14:0] i_rom_addr, input [7:0] i_rom_data, input i_old_set, input [7:0] i_dsw_a, input [7:0] i_dsw_b,
	input i_raw, input [3:0] i_steer_in, input i_nmi_in, input [2:0] i_buttons, input i_coin1, input i_coin2,
	input [7:0] i_joy, input [15:0] i_stick_l, input [15:0] i_stick_r, input [7:0] i_paddle, input [8:0] i_spinner, input [24:0] i_mouse, input i_direct,
	input i_panel_on, input i_flip, input [3:0] i_h_adj, input [3:0] i_v_adj,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg reset = 0; reg pause = 0; reg as_mame = 0; reg mame_night = 0; reg rom_wr = 0; reg [14:0] rom_addr = 0; reg [7:0] rom_data = 0; reg old_set = 0; reg [7:0] dsw_a = 0; reg [7:0] dsw_b = 0; reg raw = 0; reg [3:0] steer_in = 0; reg nmi_in = 0; reg [2:0] buttons = 0; reg c1i = 0; reg c2i = 0; reg [7:0] joy = 0; reg [15:0] stick_l = 0; reg [15:0] stick_r = 0; reg [7:0] paddle = 0; reg [8:0] spinner = 0; reg [24:0] mouse = 0; reg direct = 0; reg panel_on = 0; reg flip = 0; reg [3:0] h_adj = 0; reg [3:0] v_adj = 0; 
always @(posedge clk) begin reset <= i_reset; pause <= i_pause; as_mame <= i_as_mame; mame_night <= i_mame_night; rom_wr <= i_rom_wr; rom_addr <= i_rom_addr; rom_data <= i_rom_data; old_set <= i_old_set; dsw_a <= i_dsw_a; dsw_b <= i_dsw_b; raw <= i_raw; steer_in <= i_steer_in; nmi_in <= i_nmi_in; buttons <= i_buttons; c1i <= i_coin1; c2i <= i_coin2; joy <= i_joy; stick_l <= i_stick_l; stick_r <= i_stick_r; paddle <= i_paddle; spinner <= i_spinner; mouse <= i_mouse; direct <= i_direct; panel_on <= i_panel_on; flip <= i_flip; h_adj <= i_h_adj; v_adj <= i_v_adj; end
wire [3:0] sc; wire [1:0] pc; wire g, sn, frame_tick, game_on, c1, c2;
controls controls (.clk(clk), .reset(reset), .on(game_on), .tick(frame_tick), .coin1_in(c1i), .coin2_in(c2i), .coin1(c1), .coin2(c2), .joy(joy), .stick_l(stick_l), .stick_r(stick_r), .paddle(paddle), .spinner(spinner), .mouse(mouse),
	.stick_direct(direct), .steer_speed(2'd0), .steer_rev(1'b0), .steer_code(sc), .steer_nmi(sn), .pedal_code(pc), .gear(g));
wire [3:0] steer_code = raw ? steer_in : sc;
wire       steer_nmi  = raw ? nmi_in : sn;
wire [1:0] pedal_code = raw ? ~buttons[1:0] : pc;
wire       gear       = raw ? ~buttons[2] : g;
wire       coin1      = raw ? c1i : c1;
wire       coin2      = raw ? c2i : c2;
board board (.*);
endmodule
