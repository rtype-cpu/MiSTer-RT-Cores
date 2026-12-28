//============================================================================
//  Arcade: Night Mare / Clean Octopus for MiSTer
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
	"A.NIGHTMARE;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[14],Colors,Original Board,MAME;",
	"P1,CRT Settings;",
	"P1O[9:8],Refresh Rate,50 Hz (original),54 Hz (added),60 Hz (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[12:11],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"R[10],Save Settings and Scores;",
	"-;",
	"R[0],Reset;",
	"J1,Ink,Jump,Start 1P,Start 2P,Coin,Pause,Coin 2,Service,Tilt;",
	"jn,A,B,Start,R,Select,L,X,,;",
	"V,v",`BUILD_DATE
};

////////////////////   HPS   //////////////////////

wire         clk_sys, pll_locked;

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr, ioctl_upload, ioctl_rd;
reg          upload_req = 0;
wire   [7:0] ioctl_din;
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
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(upload_req),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),
	.ioctl_rd(ioctl_rd),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 EEPROM
wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

// joy: 0 right, 1 left, 2 down, 3 up, 4 ink, 5 jump, 6 start 1, 7 start 2, 8 coin 1,
//      9 pause, 10 coin 2, 11 service, 12 tilt
// Upright: every controller plays both turns. The second port is read for player 2
// of a cocktail cabinet, so it gets the same controls.
wire [31:0] joy = joystick_0 | joystick_1;
wire  [3:0] dir = {joy[1], joy[0], joy[2], joy[3]};
wire  [7:0] in0 = ~{dir, dir};
wire  [7:0] in1 = ~{joy[4], joy[5], joy[4], joy[5], joy[10], joy[8], joy[7], joy[6]};
wire        pause_btn = joy[9];

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

// The EEPROM is saved when the menu opens after a change, or on request
wire nv_written;
reg  nv_dirty = 0, osd_old = 0, save_old = 0;
always @(posedge clk_sys) begin
	osd_old    <= OSD_STATUS;
	save_old   <= status[10];
	upload_req <= 0;
	if (nv_written) nv_dirty <= 1;
	if ((OSD_STATUS & ~osd_old & nv_dirty) | (status[10] & ~save_old)) begin
		upload_req <= 1;
		nv_dirty   <= 0;
	end
	if (ioctl_download) nv_dirty <= 0;
end

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

// Only for 15 kHz: the scandoubler needs dots of one length
wire [1:0] short_pic = (forced_scandoubler || status[6:4] != 0) ? 2'd0 : status[12:11];

wire [1:0] rate;
start_rate start_rate
(
	.clk(clk_sys), .locked(pll_locked), .reset(reset), .download(ioctl_download && ioctl_index[7:0] == 0),
	.rate(status[9:8]), .rate_o(rate)
);

nightmare_core core
(
	.clk(clk_sys), .reset(reset), .vreset(~pll_locked), .pause(pause),
	.rom_we(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:15]),
	.rom_a(ioctl_addr[14:0]), .rom_d(ioctl_dout),
	.nv_a(ioctl_addr[5:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din),
	.nv_we(ioctl_wr && ioctl_index[7:0] == 4 && !ioctl_addr[26:6]), .nv_written(nv_written),
	.in0(in0), .in1(in1), .service(joy[11]), .tilt(joy[12]),
	.flip(status[7]), .rate(rate),
	.h_adj(status[19:16]), .v_adj(status[23:20]), .short_pic(short_pic), .mame_col(status[14]),
	.ce_pix(ce_pix), .r(rgb[23:16]), .g(rgb[15:8]), .b(rgb[7:0]),
	.hs(hsync), .vs(vsync), .hb(hblank), .vb(vblank),
	.ic10(), .audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   CLOCK   ////////////////////

pll pll
(
	.refclk(CLK_50M),
	.rst(1'b0),
	.outclk_0(clk_sys),      // 43.264 MHz, 4 x 10.816 MHz
	.locked(pll_locked)
);

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(280, 24) arcade_video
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
