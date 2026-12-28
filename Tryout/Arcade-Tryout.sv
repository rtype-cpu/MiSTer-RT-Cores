//============================================================================
//  Arcade: Pro Baseball Skill Tryout (Data East, 1985) for MiSTer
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
	"A.TRYOUT;;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"-;",
	"O[7],Flip Screen (added),Off,On;",
	"O[19:16],CRT H Position,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"O[23:20],CRT V Position,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause;",
	"jn,A,B,Start,X,Select,R,Y,L;",
	"V,v",`BUILD_DATE
};

//////////////////////////// clock

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),       // 48 MHz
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

reg [7:0] dsw = 8'hBF;
always @(posedge clk_sys) if(ioctl_wr && ioctl_index == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

reg [7:0] rst_cnt = '1;
wire      rst_req = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;
always @(posedge clk_sys) begin
	if(rst_req)              rst_cnt <= '1;
	else if(|rst_cnt)        rst_cnt <= rst_cnt - 1'd1;
end
wire reset = |rst_cnt;

//////////////////////////// controls

wire [31:0] joy = joy0 | joy1;

reg pause = 0;
always @(posedge clk_sys) begin
	reg old;
	old <= joy[11];
	if(~old & joy[11]) pause <= ~pause;
	if(reset) pause <= 0;
end

// An upright cabinet has one set of controls, used by both players in turn:
// either pad works there. A cocktail table (DIP 7 off) has two.
wire [31:0] j1 = dsw[6] ? joy0 : joy;

wire [7:0] p1 = {2'b11, ~j1[5],   ~j1[4],   ~j1[2],   ~j1[3],   ~j1[1],   ~j1[0]};
wire [7:0] p2 = {2'b11, ~joy1[5], ~joy1[4], ~joy1[2], ~joy1[3], ~joy1[1], ~joy1[0]};

//////////////////////////// board

wire        ce_pix, hbl, vbl, hs, vs;
wire  [7:0] r, g, b;
wire signed [15:0] audio;
wire        turn = status[7];

tryout board
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause),

	.p1(p1),
	.p2(p2),
	.start_n(~{joy[7], joy[6]}),
	.coin_n(~{joy[9], joy[8]}),
	.service_n(~joy[10]),
	.dsw(dsw),

	.turn(turn),
	.h_adj(status[19:16]),
	.v_adj(status[23:20]),
	.ce_pix(ce_pix),
	.hblank(hbl),
	.vblank(vbl),
	.hsync(hs),
	.vsync(vs),
	.r(r),
	.g(g),
	.b(b),

	.audio(audio),

	.dl_wr(ioctl_wr && ioctl_index == 0 && ioctl_addr[26:18] == 0),
	.dl_addr(ioctl_addr[17:0]),
	.dl_data(ioctl_dout)
);

assign AUDIO_L  = audio;
assign AUDIO_R  = audio;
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
	.RGB_in({r, g, b}),
	.HBlank(hbl),
	.VBlank(vbl),
	.HSync(hs),
	.VSync(vs),
	.fx(status[6:4])
);

screen_rotate screen_rotate
(
	.*,
	.rotate_ccw(turn),            // the HDMI picture stays upright with Flip Screen on
	.no_rotate(no_rotate),
	.flip(1'b0)
);

endmodule
