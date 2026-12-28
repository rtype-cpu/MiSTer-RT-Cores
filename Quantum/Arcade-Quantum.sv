//============================================================================
//  Arcade: Quantum (General Computer / Atari, 1982) for MiSTer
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

assign LED_USER  = ioctl_download | led[0];     // the lights of the start buttons
assign LED_DISK  = 0;
assign LED_POWER = {1'b1, led[1]};
assign BUTTONS   = 0;
assign AUDIO_MIX = 0;

`include "build_id.v"
localparam CONF_STR = {
	"A.QUANTUM;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[5:4],Scandoubler Fx,None,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Lines,Sharp,Soft;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[10:9],Trackball Speed,Normal,Slow,Fast,Fastest;",
	"O[12:11],Stick and Pad Speed,Normal,Slow,Fast,Fastest;",
	"O[14],Self Test,Off,On;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Start 1P,Start 2P,Left Coin,Right Coin,Aux Coin,Self Test,Pause;",
	"jn,Start,R,Select,X,Y,,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 48.384 MHz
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
wire         ioctl_upload;
wire   [7:0] ioctl_din;
wire         ioctl_upload_req;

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
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(ioctl_upload_req),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),
	.ioctl_rd(),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_l_analog_0(analog_0),
	.joystick_l_analog_1(analog_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 saved scores, 254 switches: SW2, SW1
reg [7:0] sw2 = 0, sw1 = 0;
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) begin
		if (ioctl_addr[0]) sw1 <= ioctl_dout; else sw2 <= ioctl_dout;
	end

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire [3:0] track_h, track_v;
wire [5:0] sys_n;
wire       pause_btn, held;
controls controls
(
	.clk(clk_sys), .joy1(joystick_0), .joy2(joystick_1), .ana1(analog_0), .ana2(analog_1), .mouse(ps2_mouse),
	.ball_speed(status[10:9]), .pad_speed(status[12:11]), .test_sw(status[14]), .held(held),
	.track_h(track_h), .track_v(track_v), .sys_n(sys_n), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

// the saved scores go to the SD card when the menu is opened
wire nv_change;
nvsave nvsave(.clk(clk_sys), .change(nv_change), .menu(OSD_STATUS), .req(ioctl_upload_req));

wire        ce_pix;
wire  [7:0] r, g, b;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;
wire  [1:0] led;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .held(held), .as_mame(1'b0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:17]),
	.rom_addr(ioctl_addr[16:0]), .rom_data(ioctl_dout),
	.sw1(sw1), .sw2(sw2), .sys_n(sys_n), .track_h(track_h), .track_v(track_v),
	.track_2(), .led(led), .coin_count(),
	.nv_hold(ioctl_upload | (ioctl_download && ioctl_index[7:0] == 4)),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:8]),
	.nv_addr(ioctl_addr[7:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din), .nv_change(nv_change),
	.flip(status[7]), .softer(status[8]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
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

arcade_video #(640, 24) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in({r, g, b}),
	.HBlank(hblank),
	.VBlank(vblank),
	.HSync(hsync),
	.VSync(vsync),
	.fx({&status[5:4], ^status[5:4], status[5] & ~status[4]})     // 0, 2, 3, 4: no HQ2x, it needs too much memory at 640 dots
);

wire no_rotate  = horizontal;
wire rotate_ccw = ~status[7];                   // upright on HDMI with Flip Screen, too
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
