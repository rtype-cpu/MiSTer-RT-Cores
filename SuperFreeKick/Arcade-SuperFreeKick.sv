//============================================================================
//  Arcade: Super Free Kick (Haesung, 1988) for MiSTer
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
	"A.SFKICK;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"P2,Dial;",
	"P2O[9:8],Pad and Stick Speed,Normal,Fast,Very Fast,Slow;",
	"P2O[11:10],Spinner Sensitivity,1x,2x,4x,0.5x;",
	"P2O[12],Spinner Direction,Normal,Reversed;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Shoot,Start 1P,Start 2P,Coin 1,Coin 2,Pause;",
	"jn,A,Start,X,Select,R,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 42.954544 MHz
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
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 program, 254 switches. The .mra holds them in the order of the board (SW1:1 is bit 0), so that every
// setting is a run of bits; the program reads them in another order.
reg [7:0] sw1 = 8'hef, sw2 = 8'h97;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) begin
	if (ioctl_addr == 0) sw1 <= ioctl_dout;
	if (ioctl_addr == 1) sw2 <= ioctl_dout;
end
wire [7:0] dsw1 = {sw1[6], sw1[4], sw1[2], sw1[0], sw1[7], sw1[5], sw1[3], sw1[1]};
wire [7:0] dsw2 = {sw2[5], sw2[3], sw2[1], sw2[0], sw2[7], sw2[6], sw2[4], sw2[2]};

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire [7:0] in_0, in_1, in_dial;
wire        hblank, vblank, hsync, vsync;
wire       pause_btn;
controls controls
(
	.clk(clk_sys), .joy1(joystick_0[9:0]), .joy2(joystick_1[9:0]), .shoot(ps2_mouse[0]),
	.in_0(in_0), .in_1(in_1), .pause(pause_btn)
);

reg  vbl_old = 0;
always @(posedge clk_sys) vbl_old <= vblank;
dial dial
(
	.clk(clk_sys), .frame(vblank & ~vbl_old & ~pause),
	.left(joystick_0[1] | joystick_1[1]), .right(joystick_0[0] | joystick_1[0]), .fast(1'b0), .pad_speed(status[9:8]),
	.stick0(stick_0[7:0]), .stick1(stick_1[7:0]), .spin0(spinner_0), .spin1(spinner_1), .mouse(ps2_mouse),
	.spin_sens(status[11:10]), .reverse(status[12]), .count(in_dial)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_pix;
wire  [8:0] c;
wire signed [15:0] audio;

sfkick_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .as_mame(1'b0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:18]), .rom_addr(ioctl_addr[17:0]), .rom_data(ioctl_dout),
	.in_0(in_0), .in_1(in_1), .in_dial(in_dial), .in_dsw1(dsw1), .in_dsw2(dsw2),
	.flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.short_mode((forced_scandoubler | |status[6:4]) ? 2'd0 : status[25:24]),
	.ce_pix(ce_pix), .rgb(c), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

wire [23:0] rgb = {c[8:6], c[8:6], c[8:7], c[5:3], c[5:3], c[5:4], c[2:0], c[2:0], c[2:1]};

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
