//============================================================================
//  Arcade: G.T. Block Challenger (Sun Electronics / Gifu Tokki, 1978) for MiSTer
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
	"A.BLOCKCH;;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[8],Color Foil,Green,None;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[22:20],V Position,0,1,2,3,-4,-3,-2,-1;",
	"-;",
	"O[10:9],Spinner Speed,100%,200%,400%,50%;",
	"O[11],Spinner Direction,Normal,Reversed;",
	"O[13:12],Pad Speed,Normal,Slow,Fast,Faster;",
	"-;",
	"O[14],Coin Lockout (guess),On,Off;",
	"O[25:24],Interrupt Line (guess),64,32,96,128;",
	"O[15],Sound (invented),Off,On;",
	"O[23],Pause in this menu (added),On,Off;",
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
	.outclk_0(clk_sys),       // 36 MHz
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
wire  [15:0] stick_0, stick_1;
wire   [7:0] pot_0, pot_1;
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
	.ioctl_index(ioctl_index),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),

	.joystick_0(joy0),
	.joystick_1(joy1),
	.joystick_l_analog_0(stick_0),
	.joystick_l_analog_1(stick_1),
	.paddle_0(pot_0),
	.paddle_1(pot_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.ps2_mouse(ps2_mouse)
);

// index 0: program, 254: switches (byte 0 = port 10, byte 1: obstacles, barriers, oil, speed 1, speed 2, paddles, cabinet)
reg [7:0] dsw0 = 8'hFD, dsw1 = 8'hFE;
always @(posedge clk_sys) if(ioctl_wr && ioctl_index == 254) begin
	if(ioctl_addr == 0) dsw0 <= ioctl_dout;
	if(ioctl_addr == 1) dsw1 <= ioctl_dout;
end

wire rom_wr = ioctl_wr && ioctl_index == 0 && ioctl_addr[26:12] == 0;

reg [7:0] rst_cnt = '1;
wire      rst_req = RESET | status[0] | buttons[1] | (ioctl_download && ioctl_index == 0) | ~pll_locked;
always @(posedge clk_sys) begin
	if(rst_req)              rst_cnt <= '1;
	else if(|rst_cnt)        rst_cnt <= rst_cnt - 1'd1;
end
wire reset = |rst_cnt;

//////////////////////////// controls

wire       frame;
wire       upright = dsw1[6];
wire [7:0] pos_0, pos_1;

// An upright cabinet has one paddle for both players: either controller moves it.
// On the table each player has his own.
reg  [8:0] sp_mix = 0;
reg        sp0_t = 0, sp1_t = 0;
always @(posedge clk_sys) begin
	sp0_t <= spinner_0[8];
	sp1_t <= spinner_1[8];
	if(sp0_t != spinner_0[8])                sp_mix <= {~sp_mix[8], spinner_0[7:0]};
	else if(upright && sp1_t != spinner_1[8]) sp_mix <= {~sp_mix[8], spinner_1[7:0]};
end

paddle knob_0
(
	.clk(clk_sys), .reset(reset), .frame(frame),
	.left(joy0[1] | (upright & joy1[1])), .right(joy0[0] | (upright & joy1[0])), .pad_speed(status[13:12]),
	.spinner(sp_mix), .mouse(ps2_mouse), .spin_sens(status[10:9]), .spin_rev(status[11]),
	.stick(stick_0[7:0]), .pot(pot_0), .pos(pos_0)
);

paddle knob_1
(
	.clk(clk_sys), .reset(reset), .frame(frame),
	.left(joy1[1]), .right(joy1[0]), .pad_speed(status[13:12]),
	.spinner(spinner_1), .mouse(25'd0), .spin_sens(status[10:9]), .spin_rev(status[11]),
	.stick(stick_1[7:0]), .pot(pot_1), .pos(pos_1)
);

wire [31:0] joy = joy0 | joy1 | {27'd0, ps2_mouse[0], 4'd0};

reg pause_t = 0;
always @(posedge clk_sys) begin
	reg old;
	old <= joy[8];
	if(~old & joy[8]) pause_t <= ~pause_t;
	if(reset) pause_t <= 0;
end
wire pause = (pause_t | (OSD_STATUS & ~status[23])) & ~reset;

//////////////////////////// board

wire       ce_pix, hbl, vbl, hs, vs, dot;
wire [2:0] snd;
wire [1:0] lamp;

blockch_board board
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause),

	.serve_n(~joy[4]),
	.start1_n(~joy[5]),
	.start2_n(~joy[6]),
	.coin_n(~joy[7]),
	.pot1(pos_0),
	.pot2(8'd240 - pos_1),    // he sits on the other side: his left is the board's right
	.sw_a(dsw0),
	.sw_b({dsw1[3], dsw1[2], dsw1[1], dsw1[0]}),
	.sw_upright(upright),
	.sw_paddle1(dsw1[5]),
	.sw_speed2(dsw1[4]),
	.lockout_en(~status[14]),
	.int2_sel(status[25:24]),

	.snd(snd),
	.lockout(),
	.counter(),
	.lamp(lamp),

	.flip(status[7]),
	.h_adj(status[19:16]),
	.v_adj(status[22:20]),
	.ce_pix(ce_pix),
	.hblank(hbl),
	.vblank(vbl),
	.hsync(hs),
	.vsync(vs),
	.dot(dot),
	.frame(frame),

	.dl_wr(rom_wr),
	.dl_addr(ioctl_addr[11:0]),
	.dl_data(ioctl_dout)
);

wire signed [15:0] beep;
blockch_snd blockch_snd(.clk(clk_sys), .reset(reset), .pause(pause), .num(snd), .out(beep));
assign AUDIO_L  = status[15] ? beep : 16'd0;
assign AUDIO_R  = AUDIO_L;
assign LED_USER = ioctl_download | (|lamp);       // start lamps

//////////////////////////// video

wire no_rotate = status[3] | direct_video;

wire [1:0] ar = status[2:1];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 12'd4 : 12'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 12'd3 : 12'd4) : 12'd0;

// The monitor is black and white behind a green foil (colour as in MAME)
wire [23:0] rgb = !dot ? 24'h000000 : status[8] ? 24'hFFFFFF : 24'h1AFF4D;

arcade_video #(.WIDTH(368), .DW(24)) arcade_video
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
	.rotate_ccw(~status[7]),      // the monitor is turned counterclockwise; upright on HDMI with Flip Screen, too
	.no_rotate(no_rotate),
	.flip(1'b0)
);

endmodule
