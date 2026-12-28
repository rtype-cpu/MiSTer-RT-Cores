//============================================================================
//  Arcade: Atari / Centuri Tunnel Hunt for MiSTer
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
	"A.TUNNELHUNT;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen,Off,On;",
	"O[8],Mirror (original cabinet),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,-12,-11,-10,-9,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[10:9],Digital stick speed,Medium,Slow,Fast;",
	"O[11],Teach stick at start,On,Off;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"O[12],Self test,Off,On;",
	"R[0],Reset;",
	"J1,Fire,Shield,Start,Coin,Coin 2,Pause,Tilt;",
	"jn,A,B,Start,Select,-,-,-;",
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

// Index 0 program, pictures and PROMs. Index 254 switches, in this order so
// that those of one setting stand side by side:
//   byte 0: B4 1-7, byte 1: B3 5 4 2 1, B4 8, B3 3 (1 = on)
reg [7:0] dsw0 = 8'h02, dsw1 = 8'h09;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) begin
	if (ioctl_addr[0]) dsw1 <= ioctl_dout;
	else dsw0 <= ioctl_dout;
end
wire [7:0] dsw_b4 = {dsw1[4], dsw0[6:0]};
wire [4:0] dsw_b3 = {dsw1[0], dsw1[1], dsw1[5], dsw1[2], dsw1[3]};

wire rom_wr = ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:14];
wire reset  = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

wire [7:0] in0, pot_x, pot_y;
wire       pause_btn, b_vblank;
controls controls
(
	.clk(clk_sys), .reset(reset), .frame(b_vblank), .paused(pause),
	.joy(joystick_0[15:0] | joystick_1[15:0]), .stick_x(stick_0[7:0]), .stick_y(stick_0[15:8]),
	.test(status[12]), .speed(status[10:9]), .teach_off(status[11]),
	.in0(in0), .pot_x(pot_x), .pot_y(pot_y), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

// The cabinet shows the monitor in a mirror. Without one, the rows (tube turned
// clockwise) or the pixels of each row (counterclockwise) have to go backwards.
wire mirror = status[8];
wire turn_v = ~mirror & ~status[7];
wire turn_h = ~mirror &  status[7];

wire        ce_half, b_hblank, b_vsync;
wire  [3:0] shade;
wire  [7:0] prom_bg, prom_r;
wire  [8:0] h;
wire [15:0] vol0, vol1;
tunhunt_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .turn_v(turn_v),
	.rom_wr(rom_wr), .rom_addr(ioctl_addr[13:0]), .rom_data(ioctl_dout),
	.in0(in0), .dsw_b4(dsw_b4), .dsw_b3(dsw_b3), .pot_x(pot_x), .pot_y(pot_y),
	.ce_half(ce_half), .shade(shade), .prom_bg(prom_bg), .prom_r(prom_r),
	.hblank(b_hblank), .vblank(b_vblank), .hsync(), .vsync(b_vsync), .h(h), .vpos(),
	.out0(), .vol0(vol0), .vol1(vol1), .pokey_ce()
);

wire        ce_pix, hblank, vblank, hsync, vsync;
wire [23:0] rgb;
video_out video_out
(
	.clk(clk_sys), .ce(ce_half), .turn_h(turn_h), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.shade(shade), .prom_bg(prom_bg), .prom_r(prom_r), .hblank(b_hblank), .vblank(b_vblank), .h(h),
	.ce_pix(ce_pix), .o_hblank(hblank), .o_vblank(vblank), .o_hsync(hsync), .o_vsync(vsync), .rgb(rgb)
);

wire signed [15:0] audio;
sound sound (.clk(clk_sys), .reset(reset), .pause(pause), .vol0(vol0), .vol1(vol1), .audio(audio));
assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(512, 24) arcade_video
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
