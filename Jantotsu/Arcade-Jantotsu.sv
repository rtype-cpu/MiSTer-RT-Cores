//============================================================================
//  Arcade: Jantotsu (Sanritsu, 1983) for MiSTer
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
	"A.JANTOTSU;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Press Tile,Pon,Chi,Kan,Reach,Ron,Start 1P,Coin 1,Start 2P,Coin 2,Nagare,Yes,No,Pause;",
	"jn,A,B,X,Y,L,R,Start,Select;",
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
wire  [10:0] ps2_key;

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
	.ps2_key(ps2_key)
);

////////////////////   GAME   /////////////////////

// Index 0 program, 254 the two groups of eight switches
reg [7:0] dsw1 = 8'h10, dsw2 = 8'h47;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) begin
	if (ioctl_addr == 0) dsw1 <= ioctl_dout;
	if (ioctl_addr == 1) dsw2 <= ioctl_dout;
end

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire [7:0] key_row;
wire [5:0] in_key;
wire [1:0] in_coin;
wire [3:0] mark1, mark2;
wire       playing, pause_btn, halt;
controls controls
(
	.clk(clk_sys), .joy1(joystick_0[17:0]), .joy2(joystick_1[17:0]), .ps2_key(ps2_key), .playing(playing), .halt(halt), .turn(status[7]),
	.key_row(key_row), .in_key(in_key), .in_coin(in_coin), .mark1(mark1), .mark2(mark2), .pause(pause_btn)
);

reg paused = 0, pause_old = 0, osd = 0, osd1 = 0;
always @(posedge clk_sys) begin
	{osd, osd1} <= {osd1, OSD_STATUS};
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (osd & ~status[13])) & ~reset;

wire        ce_pix;
wire  [7:0] prom;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;

jantotsu_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .halt(halt), .as_mame(1'b0), .mame_late(6'd0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:17]), .rom_addr(ioctl_addr[16:0]), .rom_data(ioctl_dout),
	.in_dsw1(dsw1), .in_dsw2(dsw2), .in_coin(in_coin), .in_key(in_key), .key_row(key_row),
	.turn(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]), .mark1(mark1), .mark2(mark2), .playing(playing),
	.ce_pix(ce_pix), .prom_q(prom), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

// Resistors at the colour PROM: 1k, 470, 220 ohm for red and green, 470 and 220 ohm for blue
function [7:0] level(input [2:0] b);
	level = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
wire [23:0] rgb = {level(prom[2:0]), level(prom[5:3]), level({prom[7:6], 1'b0})};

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
