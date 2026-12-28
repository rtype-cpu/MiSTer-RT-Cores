//============================================================================
//  Arcade: Data East 18 Holes Pro Golf for MiSTer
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
	"A.PROGOLF;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen,Off,On;",
`ifdef DEFAULT_57HZ
	"O[8],Frame Rate,57 Hz,52 Hz;",
`else
	"O[8],Frame Rate,52 Hz,57 Hz;",
`endif
	"O[9],Narrow Picture at 57 Hz,Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"R[0],Reset;",
	"J1,Shot,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause;",
	"jn,A,Start,R,Select,Y,L,X;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 42.38 MHz, 4 x the board's crystal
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

// Index 1, bit 0: the version with the DECO CPU-6 module
reg mod = 0;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 1 && !ioctl_addr) mod <= ioctl_dout[0];

reg [7:0] sw[2] = '{8'h10, 8'h00};
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) sw[ioctl_addr[0]] <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | (ioctl_download && ioctl_index[7:0] == 0);

wire [31:0] joy = joystick_0 | joystick_1;

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[10];
	if (joy[10] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

// Bits: 0 right, 1 left, 2 down, 3 up, 4 shot, 5 start 1P, 6 start 2P, 7 coin 1, 8 coin 2, 9 service, 10 pause.
// An upright cabinet has one stick for both players, a cocktail table has two.
wire        cocktail = ~sw[0][4];
wire [31:0] s1 = cocktail ? joystick_0 : joy;
wire [31:0] s2 = cocktail ? joystick_1 : joy;

reg [7:0] p1, p2;
reg [1:0] coin;
always @(posedge clk_sys) begin
	p1   <= {joy[5], 2'b00, s1[4], s1[2], s1[3], s1[0], s1[1]};
	p2   <= {joy[6], 2'b00, s2[4], s2[2], s2[3], s2[0], s2[1]};
	coin <= {joy[8] | joy[9], joy[7] | joy[9]};
end

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

// The saved settings arrive some time after the start of the core. Until the ROMs are there and
// 0.8 s longer the rate is 57 Hz, so that a monitor that can't hold 52 Hz never gets it.
// DEFAULT_57HZ: a build that also stays there without a setting.
`ifdef DEFAULT_57HZ
wire want_57 = ~status[8];
`else
wire want_57 = status[8];
`endif
reg        rom_seen = 0, short_frame = 1;
reg [24:0] rate_wait = 0;
always @(posedge clk_sys) begin
	if (ioctl_download && ioctl_index[7:0] == 0) rom_seen <= 1;
	if (ioctl_download || !rom_seen) rate_wait <= 0;
	else if (!(&rate_wait)) rate_wait <= rate_wait + 1'd1;
	if (&rate_wait) short_frame <= want_57;
end

progolf_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .cpu6(mod),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:16]),
	.rom_addr(ioctl_addr[15:0]), .rom_data(ioctl_dout),
	.p1(p1), .p2(p2), .coin(coin), .dsw1(sw[0]), .dsw2(sw[1]),
	.osd_flip(status[7]), .short_frame(short_frame), .narrow(status[9]), .h_adj(status[19:16]), .v_adj(status[23:20]),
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
