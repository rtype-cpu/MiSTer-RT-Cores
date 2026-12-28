//============================================================================
//  Arcade: Future Flash / Laser Base for MiSTer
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

assign VGA_F1 = 0;
assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;
assign FB_FORCE_BLANK = 0;

assign AUDIO_MIX = 0;
assign LED_DISK  = 0;
assign LED_POWER = 0;
assign LED_USER  = ioctl_download;
assign BUTTONS   = 0;

wire [1:0] ar = status[122:121];
wire       no_rotate = status[2] | direct_video;
assign VIDEO_ARX = (!ar) ? (no_rotate ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 13'd3 : 13'd4) : 13'd0;

`include "build_id.v"
localparam CONF_STR = {
	"A.FUTFLASH;;",
	"H0O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[2],Orientation,Vert,Horz;",
	"O[5:3],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[6],Flip Screen (added),Off,On;",
	"O[10:7],CRT H Position,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"O[14:11],CRT V Position,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[16:15],Stick Speed,Normal,Slow,Fast,Fastest;",
	"O[18:17],Trackball Speed,1x,1/2x,2x,4x;",
	"-;",
	"DIP;",
	"-;",
	"O[23],Pause when OSD is open,On,Off;",
	"O[19],Service Mode,Off,On;",
	"h1O[22:20],Service Test,Work RAM,Picture RAM F,Picture RAM B,ROM,CRT Invert,Switches,Color,Sound;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin 1,Coin 2,Service Coin,Pause;",
	"jn,A,Start,B,Select,X,Y,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),       // 33.336 MHz, twice the board's crystal
	.locked(pll_locked)
);

////////////////////   HPS   ///////////////////

wire         forced_scandoubler, direct_video, video_rotated;
wire   [1:0] buttons;
wire [127:0] status;
wire  [21:0] gamma_bus;
wire         ioctl_download, ioctl_wr;
wire  [15:0] ioctl_index;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire  [31:0] joy0, joy1;
wire  [15:0] ana0, ana1;
wire  [24:0] ps2_mouse;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.EXT_BUS(),
	.gamma_bus(gamma_bus),

	.forced_scandoubler(forced_scandoubler),
	.direct_video(direct_video),
	.video_rotated(video_rotated),

	.buttons(buttons),
	.status(status),
	.status_menumask({14'd0, status[19], direct_video}),

	.ioctl_download(ioctl_download),
	.ioctl_index(ioctl_index),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_wait(1'b0),

	.joystick_0(joy0),
	.joystick_1(joy1),
	.joystick_l_analog_0(ana0),
	.joystick_l_analog_1(ana1),
	.ps2_mouse(ps2_mouse)
);

wire rom_we = ioctl_wr & ioctl_download & (ioctl_index == 0) & (ioctl_addr < 27'h7800);

reg [7:0] dip = 8'hF6;
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index == 254 && ioctl_addr == 0) dip <= ioctl_dout;

reg reset = 1;
always @(posedge clk_sys)
	reset <= RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index == 0);

////////////////////   CONTROLS   ///////////////////

wire [7:0] sw;
wire       add0, add1;
wire signed [9:0] dx0, dy0, dx1, dy1;
wire [1:0] sx, sy, nx, ny;
wire       tb_sel, line_tick, vblank, halt;
reg        vb_d;
always @(posedge clk_sys) vb_d <= vblank;

controls controls
(
	.clk(clk_sys), .reset(reset), .halt(halt), .frame(vblank & ~vb_d),
	.joy0(joy0), .joy1(joy1), .ana0(ana0), .ana1(ana1), .mouse(ps2_mouse),
	.stick_speed(status[16:15]), .ball_speed(status[18:17]),
	.cocktail(dip[0]), .test(status[19]),
	.add0(add0), .add1(add1), .dx0(dx0), .dy0(dy0), .dx1(dx1), .dy1(dy1), .sw(sw)
);

trackball ball0 (.clk(clk_sys), .reset(reset), .tick(line_tick & ~halt), .active(~tb_sel), .add(add0), .dx(dx0), .dy(dy0),
	.sx(sx[0]), .sy(sy[0]), .nx(nx[0]), .ny(ny[0]));
trackball ball1 (.clk(clk_sys), .reset(reset), .tick(line_tick & ~halt), .active( tb_sel), .add(add1), .dx(dx1), .dy(dy1),
	.sx(sx[1]), .sy(sy[1]), .nx(nx[1]), .ny(ny[1]));

////////////////////   PAUSE   ///////////////////

wire pause_btn = joy0[10] | joy1[10];
reg  paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = paused | (OSD_STATUS & ~status[23]);

////////////////////   GAME   ///////////////////

wire       ce_pix, hblank, hsync, vsync;
wire [7:0] rgb;
wire [8:0] px;
wire [7:0] py;
wire [6:0] audio;

futureflash futureflash
(
	.clk(clk_sys),
	.reset(reset), .pause(pause), .halt(halt),
	.mame_mode(1'b0),

	.rom_we(rom_we), .rom_addr(ioctl_addr[14:0]), .rom_data(ioctl_dout),

	// in service mode the DIP switches pick the test, one switch on at a time
	.dsw(status[19] ? ~(8'd1 << status[22:20]) : dip),
	.sw(sw),
	.tb_sx(sx), .tb_sy(sy), .tb_nx(nx), .tb_ny(ny), .tb_sel(tb_sel), .line_tick(line_tick),

	.hpos(status[10:7]), .vpos(status[14:11]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.px(px), .py(py),
	.audio(audio), .sol()
);

assign AUDIO_L = {1'b0, audio, 8'd0} + {3'b0, audio, 6'd0};
assign AUDIO_R = AUDIO_L;
assign AUDIO_S = 0;

////////////////////   VIDEO   ///////////////////

wire [7:0] frgb;
wire       fhb, fvb, fhs, fvs;
flipscreen flipscreen
(
	.clk(clk_sys), .ce_pix(ce_pix), .flip(status[6]),
	.rgb_in(rgb), .px(px), .py(py), .hb_in(hblank), .vb_in(vblank), .hs_in(hsync), .vs_in(vsync),
	.rgb(frgb), .hb(fhb), .vb(fvb), .hs(fhs), .vs(fvs)
);

arcade_video #(256, 8) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in(frgb),
	.HBlank(fhb), .VBlank(fvb), .HSync(fhs), .VSync(fvs),
	.fx(status[5:3])
);

wire rotate_ccw = 1;
wire flip = 0;
screen_rotate screen_rotate (.*);

endmodule
