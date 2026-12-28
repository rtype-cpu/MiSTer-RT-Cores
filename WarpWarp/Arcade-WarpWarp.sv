//============================================================================
//  Arcade: Namco Gee Bee / Warp & Warp for MiSTer
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
//  more details.
//============================================================================

module emu
(
	`include "sys/emu_ports.vh"
);

assign ADC_BUS  = 'Z;
assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;

assign VGA_F1         = 0;
assign VGA_SCALER     = 0;
assign VGA_DISABLE    = 0;
assign HDMI_FREEZE    = 0;
assign HDMI_BLACKOUT  = 0;
assign HDMI_BOB_DEINT = 0;
assign FB_FORCE_BLANK = 0;

assign LED_USER  = ioctl_download;
assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;
assign AUDIO_MIX = 0;

`include "build_id.v"
localparam CONF_STR = {
	"A.WARPWARP;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"h2O[8],Colour Film,On,Off;",
	"h3O[9],Monitor,Colour,Black & White;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"h1O[11:10],Paddle Speed,Normal,Fast,Faster,Slow;",
	"h1O[12],Paddle Direction,Normal,Reversed;",
	"O[13],Pause when OSD is open,On,Off;",
	"O[14],Sound Pitch (test),Low,High;",
	"-;",
	"DIP;",
	"h4O[15],Service Mode,Off,On;",
	"-;",
	"R[0],Reset;",
	"J1,Button,Start 1P,Start 2P,Coin,Service,Pause,Coin 2;",
	"jn,A,Start,R,Select,-,-,-;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 49.152 MHz
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download;
wire         ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire  [15:0] ioctl_index;

wire  [31:0] joystick_0, joystick_1;
wire  [15:0] joystick_l_analog_0, joystick_l_analog_1;
wire   [7:0] paddle_0, paddle_1;
wire   [8:0] spinner_0, spinner_1;
wire  [24:0] ps2_mouse;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({11'd0, has_test, is_kaitei, has_film, has_paddle, direct_video}),
	.forced_scandoubler(forced_scandoubler),
	.direct_video(direct_video),
	.video_rotated(video_rotated),
	.gamma_bus(gamma_bus),

	.ioctl_download(ioctl_download),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_l_analog_0(joystick_l_analog_0),
	.joystick_l_analog_1(joystick_l_analog_1),
	.paddle_0(paddle_0),
	.paddle_1(paddle_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 1: 0 Gee Bee, 1 Navarone, 2 Kaitei Takara Sagashi (Namco), 3 SOS,
//          4 Bomb Bee and Cutie Q, 5 Warp & Warp, 6 Kaitei Takara Sagashi (K'K-Tokki)
// Bit 3: the machine has no coin lockout
reg [3:0] mod = 0;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 1 && !ioctl_addr) mod <= ioctl_dout[3:0];

wire       tokki      = (mod[2:0] == 6);
wire [2:0] game       = tokki ? 3'd2 : mod[2:0];
wire       has_paddle = (game == 0) || (game == 4);
wire       has_film   = (game == 0) || (game == 1);
wire       is_kaitei  = (game == 2);
wire       has_test   = (game == 0) || (game == 4) || (game == 5);

reg [7:0] sw[2] = '{8'h00, 8'hFF};
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) sw[ioctl_addr[0]] <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | (ioctl_download && ioctl_index[7:0] == 0);

wire [31:0] joy = joystick_0 | joystick_1;

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[9];
	if (joy[9] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

reg vblank_old;
always @(posedge clk_sys) vblank_old <= vblank;

wire [7:0] sw0, sw1, dsw, vol;
wire       flip_latch, coin_open;
controls controls
(
	.clk(clk_sys), .frame(vblank & ~vblank_old),
	.game(game), .tokki(tokki), .flip_latch(flip_latch), .coin_open(coin_open | mod[3]),
	.joy(joy[10:0]),
	.stick_0(joystick_l_analog_0[7:0]), .stick_1(joystick_l_analog_1[7:0]),
	.paddle_0(paddle_0), .paddle_1(paddle_1),
	.spinner_0(spinner_0), .spinner_1(spinner_1), .mouse(ps2_mouse),
	.speed(status[11:10]), .reverse(status[12]), .test_mode(status[15]),
	.upright(sw[1][0]), .dip(sw[0]),
	.sw0(sw0), .sw1(sw1), .dsw(dsw), .vol(vol)
);

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

warpwarp_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .game(game),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:15]),
	.rom_addr(ioctl_addr[14:0]), .rom_data(ioctl_dout),
	.sw0(sw0), .sw1(sw1), .dsw(dsw), .vol(vol), .flip_latch(flip_latch), .coin_open(coin_open), .lamps(),
	.osd_flip(status[7]), .film(~status[8]), .mono(status[9]), .fast_v(status[14]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(272, 24) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in(rgb),
	.HBlank(hblank),
	.VBlank(vblank),
	.HSync(hsync),
	.VSync(vsync),
	.fx(status[6:4])
);

wire no_rotate  = horizontal;
wire rotate_ccw = 0;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
