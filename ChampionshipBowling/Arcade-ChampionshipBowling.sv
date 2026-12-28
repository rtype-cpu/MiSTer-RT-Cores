//============================================================================
//  Arcade: Championship Bowling (Seta / Romstar, 1989) for MiSTer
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
	"A.CHAMPBWL;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[9:8],Stick Speed,Normal,Slow,Fast,Fastest;",
	"O[11:10],Trackball Speed,1x,1/2x,2x,4x;",
	"-;",
	"O[13],Pause in this menu,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Hook Left,Hook Right,Player Change,Start 1P,Start 2P,Coin 1,Coin 2,Pause;",
	"jn,A,B,X,Start,R,Select,Y,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 48 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_upload, ioctl_wr, ioctl_wait;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, ioctl_din;
wire  [15:0] ioctl_index;
reg          save = 0;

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
	.ioctl_wait(ioctl_wait),
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_l_analog_0(analog_0),
	.joystick_l_analog_1(analog_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 saved battery RAM, 254 switches
reg [7:0] dsw = 8'hF7;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4);
reg  reset = 1;
always @(posedge clk_sys) reset <= RESET | status[0] | buttons[1] | ~pll_locked | loading;

wire       pause_btn = joystick_0[11] | joystick_1[11];
reg        paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
reg  want = 0;                      // battery RAM waits to be saved
wire stopped;                       // the game stands still
wire pause = (paused | (OSD_STATUS & ~status[13]) | want | ioctl_upload) & ~reset;

// What the game stored in the battery RAM is saved when the menu opens.
reg  osd_old = 0, changed = 0;
wire nv_changed;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	save    <= want & stopped;
	if (OSD_STATUS & ~osd_old & changed) want <= 1;
	if (ioctl_upload | ~OSD_STATUS | reset) want <= 0;
	if (ioctl_upload) changed <= 0;
	else if (nv_changed & ~reset) changed <= 1;
end

wire       frame, line_start, ball_sel, ball_clr;
wire [5:0] in1, in2;
wire [3:0] x1, y1, x2, y2;
wire [7:0] misc;
controls controls
(
	.clk(clk_sys), .reset(reset), .frame(frame & ~stopped), .line(line_start & ~stopped),
	.joy0(joystick_0[10:0]), .joy1(joystick_1[10:0]), .ana0(analog_0), .ana1(analog_1), .mouse(ps2_mouse),
	.stick_speed(status[9:8]), .ball_speed(status[11:10]),
	.cocktail(~dsw[1]), .test(~dsw[0]), .accept({misc[3], misc[2]}), .ball_sel(ball_sel), .ball_clr(ball_clr),
	.in1(in1), .in2(in2), .x1(x1), .y1(y1), .x2(x2), .y2(y2)
);

wire        ce_pix;
wire [14:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] snd_l, snd_r;

champbwl_mem game
(
	.clk(clk_sys), .locked(pll_locked), .reset(reset), .pause(pause), .paused(stopped), .as_mame(1'b0),
	.ioctl_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:25]), .ioctl_addr(ioctl_addr[24:0]), .ioctl_dout(ioctl_dout), .ioctl_wait(ioctl_wait),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:11]), .nv_q(ioctl_din), .nv_changed(nv_changed),
	.in1(in1), .in2(in2), .dsw(dsw), .x1(x1), .y1(y1), .x2(x2), .y2(y2), .ball_sel(ball_sel), .ball_clr(ball_clr), .misc(misc),
	.h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(status[25:24]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.frame(frame), .line_start(line_start), .over(), .left(snd_l), .right(snd_r), .snd_tick(),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH), .SDRAM_nCS(SDRAM_nCS),
	.SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

// inverted clock for the memory chip
altddio_out #(
	.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)
) sdramclk (
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_sys), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
);

// four times the chip's sum, limited (the game uses few of the 16 voices)
function signed [15:0] loud(input signed [15:0] s);
	loud = s > 16'sd8191 ? 16'sd32767 : s < -16'sd8192 ? 16'sh8000 : {s[13:0], 2'b00};
endfunction
reg signed [15:0] aud_l, aud_r;
always @(posedge clk_sys) begin aud_l <= loud(snd_l); aud_r <= loud(snd_r); end
assign AUDIO_L = aud_l;
assign AUDIO_R = aud_r;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(384, 24) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in({rgb[14:10], rgb[14:12], rgb[9:5], rgb[9:7], rgb[4:0], rgb[4:2]}),
	.HBlank(hblank),
	.VBlank(vblank),
	.HSync(hsync),
	.VSync(vsync),
	.fx(status[6:4])
);

// made for a monitor turned counter-clockwise; the Screen switch turns the picture by 180 degrees
wire no_rotate  = horizontal;
wire rotate_ccw = 1;
wire flip       = ~dsw[4];
screen_rotate screen_rotate (.*);

endmodule
