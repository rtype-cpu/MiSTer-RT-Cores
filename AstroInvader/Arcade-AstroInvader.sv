//============================================================================
//  Arcade: Astro Invader for MiSTer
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
	"A.ASTROINVADER;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen,Off,On;",
	"O[10],Shorter Picture (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin,Pause;",
	"jn,A,Start,R,Select,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 49.152 MHz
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

// Index 0 program and colours, 1 board (0 Kamikaze, 1 Space King 2,
// 2 Space Intruder), 254 switches.
reg [1:0] game = 0;
reg [7:0] dsw = 0;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 1   && !ioctl_addr) game <= ioctl_dout[1:0];
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr) dsw  <= ioctl_dout;
end
wire spaceint = (game == 2'd2);

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

wire       ce_board, ce_pix;
wire [7:0] in0, in1;
wire       coin, cocktail, pause_btn, halted;
controls controls
(
	.clk(clk_sys), .ce_pix(ce_board), .halted(halted), .spaceint(spaceint), .dsw(dsw),
	.joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]),
	.cocktail(cocktail), .in0(in0), .in1(in1), .coin(coin), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire [23:0] rgb_b, rgb;
wire        hblank_b, vblank_b, hsync_b, vsync_b, hblank, vblank, hsync, vsync;
wire [15:0] audio;

astinvad_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .halted(halted), .game(game), .no_wait(1'b0),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:14]),
	.rom_addr(ioctl_addr[13:0]), .rom_data(ioctl_dout),
	.in0(in0), .in1(in1), .coin(coin), .cocktail(cocktail),
	.osd_flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_board), .rgb(rgb_b), .hblank(hblank_b), .vblank(vblank_b), .hsync(hsync_b), .vsync(vsync_b),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

shorter shorter
(
	.clk(clk_sys), .enable(status[10]),
	.ce_in(ce_board), .rgb_in(rgb_b), .hblank_in(hblank_b), .vblank_in(vblank_b), .hsync_in(hsync_b), .vsync_in(vsync_b),
	.ce_out(ce_pix), .rgb_out(rgb), .hblank_out(hblank), .vblank_out(vblank), .hsync_out(hsync), .vsync_out(vsync)
);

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

// Space Intruder stands on the other side.
wire no_rotate  = horizontal;
wire rotate_ccw = ~spaceint;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
