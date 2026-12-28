//============================================================================
//  Arcade: SNK Micon-Kit series (1978) for MiSTer
//  Micon-Kit Part II, Space Micon Kit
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
	"A.MICONKIT;;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Color Overlay,On,Off;",
	"-;",
	"O[8],Flip Screen (added),Off,On;",
	"O[9],P2 Picture (added),Cocktail,Upright;",
	"O[10],P2 Controls,Own,Shared with P1;",
	"-;",
	"O[12:11],Spinner Speed,100%,200%,400%,50%;",
	"O[13],Spinner Direction,Normal,Reversed;",
	"O[15:14],Pad Speed,Normal,Slow,Fast,Faster;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Serve,Start 1P,Start 2P,Coin,Pause;",
	"jn,A,Start,X,Select,L;",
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
wire  [15:0] stick0, stick1;
wire   [7:0] pot0, pot1;
wire   [8:0] spin0, spin1;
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
	.ioctl_index(ioctl_index),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),

	.joystick_0(joy0),
	.joystick_1(joy1),
	.joystick_l_analog_0(stick0),
	.joystick_l_analog_1(stick1),
	.paddle_0(pot0),
	.paddle_1(pot1),
	.spinner_0(spin0),
	.spinner_1(spin1),
	.ps2_mouse(ps2_mouse)
);

reg space = 0;
always @(posedge clk_sys) if(ioctl_wr && ioctl_index == 1 && ioctl_addr == 0) space <= ioctl_dout[0];

reg [7:0] dsw = 8'hD4;
always @(posedge clk_sys) if(ioctl_wr && ioctl_index == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

wire rom_wr = ioctl_wr && ioctl_index == 0 && ioctl_addr[26:13] == 0;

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
	old <= joy[8];
	if(~old & joy[8]) pause <= ~pause;
	if(reset) pause <= 0;
end

wire frame;
wire [6:0] pos1, pos2;

paddle knob1
(
	.clk(clk_sys), .reset(reset), .frame(frame),
	.left(joy0[1]), .right(joy0[0]), .pad_speed(status[15:14]),
	.spinner(spin0), .mouse(ps2_mouse), .spin_sens(status[12:11]), .spin_rev(status[13]),
	.stick(stick0[7:0]), .pot(pot0), .pos(pos1)
);

paddle knob2
(
	.clk(clk_sys), .reset(reset), .frame(frame),
	.left(joy1[1]), .right(joy1[0]), .pad_speed(status[15:14]),
	.spinner(spin1), .mouse(25'd0), .spin_sens(status[12:11]), .spin_rev(status[13]),
	.stick(stick1[7:0]), .pot(pot1), .pos(pos2)
);

wire shared   = status[10];
wire serve1   = joy0[4] | ps2_mouse[0];
wire serve2   = shared ? serve1 : joy1[4];

wire [7:1] in4 = {dsw[7:4], ~joy[7], dsw[2] & ~joy[6], ~joy[5]};

//////////////////////////// board

wire        ce_pix, hbl, vbl, hs, vs;
wire [23:0] rgb;
wire [15:0] audio;
wire  [1:0] lamp;
// The games turn the picture of player 2 round for the far side of the cocktail table.
wire        p2_turn;
wire        flip = status[8] ^ (status[9] & p2_turn);

miconkit board
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause),
	.space(space),

	.serve_n(~{serve2, serve1}),
	.paddle1(7'd112 - pos1),
	.paddle2(shared ? pos1 : pos2),
	.in4(in4),

	.flip(flip),
	.overlay(~status[7]),
	.ce_pix(ce_pix),
	.hblank(hbl),
	.vblank(vbl),
	.hsync(hs),
	.vsync(vs),
	.rgb(rgb),
	.frame(frame),

	.audio(audio),
	.lamp(lamp),
	.p2_turn(p2_turn),

	.dl_wr(rom_wr),
	.dl_addr(ioctl_addr[12:0]),
	.dl_data(ioctl_dout)
);

assign AUDIO_L  = audio;
assign AUDIO_R  = audio;
assign LED_USER = ioctl_download | |lamp;

//////////////////////////// video

wire no_rotate = status[3] | direct_video;

wire [1:0] ar = status[2:1];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 12'd4 : 12'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 12'd3 : 12'd4) : 12'd0;

arcade_video #(.WIDTH(240), .DW(24)) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.ce_pix(ce_pix),
	.RGB_in(rgb),
	.HBlank(hbl),
	.VBlank(vbl),
	.HSync(hs),
	.VSync(vs),
	.fx(status[6:4])
);

screen_rotate screen_rotate
(
	.*,
	.rotate_ccw(status[8]),       // the HDMI picture stays upright with Flip Screen on
	.no_rotate(no_rotate),
	.flip(1'b0)
);

endmodule
