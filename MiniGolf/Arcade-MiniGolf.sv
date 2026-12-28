//============================================================================
//  Arcade: Mini Golf (Atari, 1978, prototype) for MiSTer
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
	"A.MINIGOLF;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[8],Pull Plunger With,Button,Button or Stick Down;",
	"O[10:9],Spinner Counts per Step,1,2,4,8;",
	"O[11],Dial Direction,Normal,Reversed;",
	"-;",
	"O[15:14],Sound,Fanfare,Fanfare+INVENTED Sounds,Off;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Putt (hold and let go),Course Select,Start,Coin 1,Coin 2,Slam Switch,Pause;",
	"jn,A,B,Start,Select,R,,L;",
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
wire  [15:0] stick_0, stick_1;
wire   [8:0] spinner_0, spinner_1;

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
	.spinner_0(spinner_0),
	.spinner_1(spinner_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches: byte 0 as the program reads it at 0040, byte 1 bit 0 the service switch
reg [7:0] dsw = 8'h40;
reg       service = 0;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) begin
	if (ioctl_addr == 0) dsw <= ioctl_dout;
	if (ioctl_addr == 1) service <= ioctl_dout[0];
end

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

// Both joysticks do the same, the two players take turns
// 0 right, 1 left, 2 down, 3 up, 4 putt, 5 course, 6 start, 7 coin 1, 8 coin 2, 9 slam switch, 10 pause
reg [10:0] joy;
always @(posedge clk_sys) joy <= joystick_0[10:0] | joystick_1[10:0];

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[10];
	if (joy[10] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

// The analog stick that is further from its middle
function [6:0] mag(input [7:0] x); mag = x[7] ? ((x == 8'h80) ? 7'd127 : 7'(-x)) : x[6:0]; endfunction
reg signed [7:0] ana_x, ana_y;
always @(posedge clk_sys) begin
	ana_x <= (mag(stick_1[7:0])  > mag(stick_0[7:0]))  ? stick_1[7:0]  : stick_0[7:0];
	ana_y <= (mag(stick_1[15:8]) > mag(stick_0[15:8])) ? stick_1[15:8] : stick_0[15:8];
end

reg [1:0] spin_old = 0;
reg       spin_strobe = 0;
reg signed [7:0] spin = 0;
always @(posedge clk_sys) begin
	spin_strobe <= 0;
	if (spinner_0[8] != spin_old[0])      begin spin_old[0] <= spinner_0[8]; spin <= spinner_0[7:0]; spin_strobe <= 1; end
	else if (spinner_1[8] != spin_old[1]) begin spin_old[1] <= spinner_1[8]; spin <= spinner_1[7:0]; spin_strobe <= 1; end
end

wire        ce_pix;
wire  [1:0] color;
wire        hblank, vblank, hsync, vsync;
wire  [7:0] lamps;
wire signed [15:0] audio;

assign LED_USER  = ioctl_download | lamps[7];   // the start lamp (its place is a guess)

minigolf_game game
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:15]), .rom_addr(ioctl_addr[14:0]), .rom_data(ioctl_dout),
	.joy(joy[9:0]), .ana_x(ana_x), .ana_y(ana_y), .spin_strobe(spin_strobe), .spin(spin), .spin_div(status[10:9]), .reverse(status[11]),
	.stick_pull(status[8]), .service(service), .dsw(dsw), .tune_on(~status[15]), .guess_on(status[15:14] == 2'd1),
	.flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .color(color), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.lamps(lamps), .audio(audio)
);

wire [23:0] rgb = (color == 2'd2) ? 24'hFFFFFF : (color == 2'd1) ? 24'h808080 : 24'h000000;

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
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
