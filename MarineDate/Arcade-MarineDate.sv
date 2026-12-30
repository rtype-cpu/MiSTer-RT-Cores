//============================================================================
//  Arcade: Marine Date (Taito, 1981) for MiSTer
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 3 of the License, or (at your option)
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
	"A.MARINEDATE;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[8],Flip Screen (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[10:9],Stick Speed,Normal,Slow,Fast,Fastest;",
	"O[12:11],Trackball Speed,1x,1/2x,2x,4x;",
	"O[14],Octopus Touch,MAME,Round (guess);",
	"O[13],Music (invented sound),Off,On;",
	"O[7],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Ink,Start 1P,Start 2P,Coin 1,Coin 2,Service,Tilt,Pause;",
	"jn,A,Start,R,Select,L,Y,,X;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 39.948 MHz, four times the crystal of the board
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
wire  [15:0] analog_0, analog_1;
wire  [24:0] ps2_mouse;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({15'd0, direct_video}),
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
	.joystick_l_analog_0(analog_0),
	.joystick_l_analog_1(analog_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

reg [7:0] sw[2] = '{8'h00, 8'h18};
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) sw[ioctl_addr[0]] <= ioctl_dout;

// The test switch is meant to be moved with the power off: reset when it changes.
reg        test_old = 0;
reg [15:0] sw_rst = 0;
always @(posedge clk_sys) begin
	test_old <= sw[1][2];
	if (test_old != sw[1][2]) sw_rst <= '1;
	else if (sw_rst != 0) sw_rst <= sw_rst - 1'd1;
end

wire rom_dl = ioctl_download && ioctl_index[7:0] == 0;
reg  reset = 1;
always @(posedge clk_sys) reset <= RESET | status[0] | buttons[1] | rom_dl | (sw_rst != 0) | ~pll_locked;

wire        frame, pause_btn, stopped;
wire  [7:0] sys;
wire [31:0] ball;
controls controls
(
	.clk(clk_sys), .reset(reset), .frame(frame & ~stopped),
	.joy_0(joystick_0), .joy_1(joystick_1), .ana_0(analog_0), .ana_1(analog_1), .mouse(ps2_mouse),
	.stick_speed(status[10:9]), .ball_speed(status[12:11]), .cocktail(~sw[1][3]),
	.sys(sys), .ball(ball), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[7])) & ~reset;

wire        ce_pix, ce_dot;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire  [7:0] bgm, sfx;

marinedt_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .paused(stopped), .mame(1'b0), .fast(1'b0), .turn(status[8]),
	.rom_wr(ioctl_wr && rom_dl && !ioctl_addr[26:16]), .rom_addr(ioctl_addr[15:0]), .rom_data(ioctl_dout),
	.dsw1(sw[0]), .dsw2(sw[1]), .sys(sys), .ball(ball),
	.h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(status[25:24]), .round(status[14]),
	.ce_pix(ce_pix), .ce_dot(ce_dot), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.frame(frame), .bgm(bgm), .sfx(sfx)
);

// The analogue sound board is not known. The music is an added option, see music.sv.
wire [15:0] audio;
music music
(
	.clk(clk_sys), .reset(reset), .ce_pix(ce_dot), .on(status[13] & ~stopped),
	.note(bgm), .enable(sfx[0]), .audio(audio)
);
assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(256, 24) arcade_video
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
wire rotate_ccw = status[8];    // HDMI stays upright when the picture is turned
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
