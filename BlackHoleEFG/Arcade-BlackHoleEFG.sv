//============================================================================
//  Arcade: Black Hole (EFG Sanremo, 1981) for MiSTer
//  MAME marks this game as not working. See README.md for what is guessed.
//
//  Copyright (C) 2026 rtype-cpu
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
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

assign VGA_F1        = 0;
assign VGA_SCALER    = 0;
assign VGA_DISABLE   = 0;
assign HDMI_FREEZE   = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;
`ifdef MISTER_FB
assign FB_FORCE_BLANK = 0;
`endif

assign AUDIO_S   = 1;
assign AUDIO_MIX = 0;

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;

//////////////////////////// menu

`include "build_id.v"
localparam CONF_STR = {
	"A.BLACKHOL;;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Dig,Fill,Start 1P,Start 2P,Coin 1,Coin 2,Pause;",
	"jn,A,B,Start,X,Select,R,L;",
	"V,v",`BUILD_DATE
};

//////////////////////////// clock

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),       // 40 MHz
	.locked(pll_locked)
);

//////////////////////////// HPS

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler, direct_video, video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr;
wire  [15:0] ioctl_index;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;

wire  [31:0] joy0, joy1;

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
	.ioctl_index(ioctl_index),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),

	.joystick_0(joy0),
	.joystick_1(joy1)
);

// index 0: program and tiles, 254: switches
reg [7:0] dsw = 8'h52;
always @(posedge clk_sys) if(ioctl_wr && ioctl_index == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

wire rom_wr = ioctl_wr && ioctl_index == 0 && ioctl_addr[26:15] == 0;

reg [7:0] rst_cnt = '1;
wire      rst_req = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;
always @(posedge clk_sys) begin
	if(rst_req)              rst_cnt <= '1;
	else if(|rst_cnt)        rst_cnt <= rst_cnt - 1'd1;
end
wire reset = |rst_cnt;

//////////////////////////// controls

// The board has one set of controls, both players use it.
wire [31:0] joy = joy0 | joy1;

wire [3:0] dir;                     // up, down, left, right
stick4 stick4(.clk(clk_sys), .in({joy[3], joy[2], joy[1], joy[0]}), .out(dir));

reg pause_t = 0;
always @(posedge clk_sys) begin
	reg old;
	old <= joy[10];
	if(~old & joy[10]) pause_t <= ~pause_t;
	if(reset) pause_t <= 0;
end
wire pause = (pause_t | (OSD_STATUS & ~status[13])) & ~reset;

//////////////////////////// board

wire       ce_pix, hbl, vbl, hs, vs;
wire [2:0] rgb;

blackhole board
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause),

	.in0(~{joy[9], joy[4], joy[5], dir[1], dir[0], dir[2], dir[3]}),
	.coin1_n(~joy[8]),
	.in1(~{joy[6], joy[7]}),
	.dsw(dsw),

	.flip(status[7]),
	.h_adj(status[19:16]),
	.v_adj(status[23:20]),
	.shorter(status[25:24]),
	.ce_pix(ce_pix),
	.hblank(hbl),
	.vblank(vbl),
	.hsync(hs),
	.vsync(vs),
	.rgb(rgb),

	.dl_wr(rom_wr),
	.dl_addr(ioctl_addr[14:0]),
	.dl_data(ioctl_dout)
);

// The board has discrete sound that nobody has described: silent.
assign AUDIO_L  = 0;
assign AUDIO_R  = 0;
assign LED_USER = ioctl_download;

//////////////////////////// video

wire no_rotate = status[3] | direct_video;

wire [1:0] ar = status[2:1];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 12'd4 : 12'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 12'd3 : 12'd4) : 12'd0;

arcade_video #(.WIDTH(256), .DW(24)) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.ce_pix(ce_pix),
	.RGB_in({{8{rgb[2]}}, {8{rgb[1]}}, {8{rgb[0]}}}),
	.HBlank(hbl),
	.VBlank(vbl),
	.HSync(hs),
	.VSync(vs),
	.fx(status[6:4])
);

screen_rotate screen_rotate
(
	.*,
	.rotate_ccw(~status[7]),      // the monitor is turned counterclockwise; upright on HDMI with Flip Screen, too
	.no_rotate(no_rotate),
	.flip(1'b0)
);

endmodule
