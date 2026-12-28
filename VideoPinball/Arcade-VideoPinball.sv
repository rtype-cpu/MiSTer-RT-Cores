//============================================================================
//  Arcade: Atari Video Pinball for MiSTer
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
	"A.VIDEOPINBALL;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen,Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[8],Table outline,On,Off;",
	"O[9],Playfield lamps,On,Off;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"O[10],Self test,Off,On;",
	"R[0],Reset;",
	"J1,Left Flipper,Right Flipper,Ball Shooter,Nudge,Start,Coin,Pause,Coin 2,Tilt;",
	"jn,A,B,X,Y,Start,Select,L,R;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 48.384 MHz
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
wire  [15:0] stick_0;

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
	.joystick_l_analog_0(stick_0)
);

////////////////////   GAME   /////////////////////

// Index 0 program and pictures, 1 board (bit 0 Solar War, bit 1 program in
// 8-bit ROMs; comes first),
// 254 switches.
reg       game = 0;
reg       byte_roms = 0;
reg [7:0] dsw = 8'h89;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 1   && !ioctl_addr) {byte_roms, game} <= ioctl_dout[1:0];
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr) dsw  <= ioctl_dout;
end

wire        rom_wr;
wire [13:0] rom_addr;
wire  [7:0] rom_data;
loader loader
(
	.clk(clk_sys), .bytes(byte_roms),
	.wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:15]), .addr(ioctl_addr[14:0]), .data(ioctl_dout),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data)
);

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

wire  [7:0] in0;
wire        nudge_n, pull, pause_btn;
wire [12:0] pull_min;
controls controls
(
	.clk(clk_sys), .joy(joystick_0[15:0] | joystick_1[15:0]), .stick_y(stick_0[15:8]), .test(status[10]),
	.in0(in0), .nudge_n(nudge_n), .pull(pull), .pull_min(pull_min), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_pix;
wire        video, outline, lamp, lamp_lit;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;

videopin_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in0(in0), .dsw(dsw), .nudge_n(nudge_n), .pull(pull), .pull_min(pull_min),
	.game(game), .flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .video(video), .outline(outline), .lamp(lamp), .lamp_lit(lamp_lit),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.leds(), .coin_counter(), .lockout(), .audio(audio)
);

// The monitor of the board is black and white. The table and the lamps were
// on a panel in the cabinet, they are added here in colour.
wire [23:0] rgb = video ? 24'hFFFFFF :
                  (outline && !status[8]) ? 24'h3C5AD2 :
                  (lamp && !status[9]) ? (lamp_lit ? 24'hFF2828 : 24'h460C0C) : 24'h000000;

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(304, 24) arcade_video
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
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
