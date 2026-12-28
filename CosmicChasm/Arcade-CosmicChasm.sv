//============================================================================
//  Arcade: Cosmic Chasm (Cinematronics / GCE) for MiSTer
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
	"A.CCHASM;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"-;",
	"O[8],Smooth Lines,Off,On;",
	"O[9],Wide Lines,Off,On;",
	"-;",
	"O[11:10],Dial Speed,Normal,Slow,Fast,Very Fast;",
	"O[12],Dial Direction,Normal,Reverse;",
	"O[14],Sound Mix,Board,MAME;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Thrust,Shield,Start 1P,Start 2P,Coin 1,Pause,Coin 2,Coin 3,Service,Tilt;",
	"jn,A,B,X,Start,R,Select,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 32 MHz
wire clk_vid;      // 64 MHz
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.outclk_1(clk_vid),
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
wire  [15:0] stick_0, stick_1;
wire   [7:0] paddle_0, paddle_1;
wire   [8:0] spinner_0, spinner_1;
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
	.joystick_l_analog_0(stick_0),
	.joystick_l_analog_1(stick_1),
	.paddle_0(paddle_0),
	.paddle_1(paddle_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches
reg [7:0] dsw = 8'hDF;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:0]) dsw <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

// The board has one set of controls: both controllers and the mouse work it
wire [31:0] joy = joystick_0 | joystick_1;
wire        pause_btn = joy[10];
reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire  [7:0] dial;
wire  [2:0] coin;
controls controls
(
	.clk(clk_sys), .pause(pause),
	.right({joystick_1[0], joystick_0[0]}), .left({joystick_1[1], joystick_0[1]}),
	.stick_1(stick_0), .stick_2(stick_1), .paddle_1(paddle_0), .paddle_2(paddle_1),
	.spinner_1(spinner_0), .spinner_2(spinner_1), .mouse(ps2_mouse),
	.speed(status[11:10]), .reverse(status[12]), .dial(dial),
	.coin_in({joy[12], joy[11], joy[9]}), .coin(coin)
);
wire fire   = joy[4] | ps2_mouse[0];
wire thrust = joy[5] | ps2_mouse[1];
wire shield = joy[6] | ps2_mouse[2];

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .as_mame(1'b0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:17]),
	.rom_a(ioctl_addr[16:0]), .rom_d(ioctl_dout),
	.dsw(dsw), .dial(dial), .btn({joy[8], joy[7], 2'b00, thrust, fire, shield, 1'b0}),
	.coin(coin), .loud_sq(status[14]), .test(joy[13]), .slam(joy[14]),
	.smooth(status[8]), .wide(status[9]), .flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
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

// the pixel strobe as one clock of 64 MHz
reg ce_old;
always @(posedge clk_vid) ce_old <= ce_pix;
wire ce_vid = ce_pix & ~ce_old;

arcade_video #(512, 24) arcade_video
(
	.*,
	.clk_video(clk_vid),
	.ce_pix(ce_vid),
	.RGB_in(rgb),
	.HBlank(hblank),
	.VBlank(vblank),
	.HSync(hsync),
	.VSync(vsync),
	.fx(status[6:4])
);

wire no_rotate  = horizontal;
wire rotate_ccw = ~status[7];      // the monitor is turned counterclockwise
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
