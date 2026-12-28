//============================================================================
//  Arcade: 3-D Bowling (Meadows Games, 1978) for MiSTer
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

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;
assign AUDIO_MIX = 0;

`include "build_id.v"
localparam CONF_STR = {
	"A.BOWL3D;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,8,9,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,8,9,10,11,12,-3,-2,-1;",
	"-;",
	"O[8],Player 2 Plays With,Own Pad,Both Pads;",
	"O[9],Player 2 Picture,Upright,Turned (cocktail);",
	"O[10],Overlapping Parts,White,Brighter as on Board;",
	"-;",
	"O[11],Sound,Off,INVENTED Sounds;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Bowl Fast,Bowl Slow,Hook Left,Hook Right,Start,Start 2 Players,Coin,Pause;",
	"jn,A,B,Y,X,Start,R,Select,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 40 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire  [15:0] ioctl_index;

wire  [31:0] joystick_0, joystick_1;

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
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches: the byte as the program reads it at 0C03
reg [7:0] dsw = 8'h00;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

// 0 right, 1 left, 4 fast, 5 slow, 6 hook left, 7 hook right, 8 start, 9 start 2 players, 10 coin, 11 pause
reg [11:0] joy0, joy1;
always @(posedge clk_sys) begin
	joy0 <= joystick_0[11:0];
	joy1 <= joystick_1[11:0];
end

reg  paused = 0, pause_old = 0;
wire pause_key = joy0[11] | joy1[11];
always @(posedge clk_sys) begin
	pause_old <= pause_key;
	if (pause_key & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_pix;
wire  [1:0] level;
wire        hblank, vblank, hsync, vsync;
wire        player2;
wire signed [15:0] audio;

assign LED_USER  = ioctl_download | player2;    // the program tells the board whose turn it is

bowl3d_game game
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:13]), .rom_addr(ioctl_addr[12:0]), .rom_data(ioctl_dout),
	.joy0(joy0[10:0]), .joy1(joy1[10:0]), .one_pad(status[8]), .dsw(dsw),
	.flip(status[7]), .cocktail(status[9]), .h_adj(status[19:16]), .v_adj(status[23:20]), .sound_on(status[11]),
	.ce_pix(ce_pix), .level(level), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.player2(player2), .audio(audio)
);

// Characters, bowler and ball come together through three equal resistors. How bright
// the parts are is a guess, the more parts the brighter is not.
wire [7:0] grey = (level == 2'd0) ? 8'h00 : (~status[10] || level == 2'd3) ? 8'hFF : level[1] ? 8'hE0 : 8'hB0;
wire [23:0] rgb = {3{grey}};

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
wire rotate_ccw = 0;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
