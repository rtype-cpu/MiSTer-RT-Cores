//============================================================================
//  Arcade: EFO Magnet System (Cedar hardware) for MiSTer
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
	"A.CEDARMAGNET;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"-;",
	"O[8],Picture rate,55 Hz,50 Hz (original);",
	"H1O[9],Game speed,55 Hz (smooth),50 Hz (original);",
	"O[7],Flip screen (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"R[11],Restart with test and settings;",
	"T[10],Test button (next page);",
	"-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Button 3,Start 1P,Start 2P,Coin 1,Coin 2,Pause,Test;",
	"jn,A,B,X,Start,Y,Select,R,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 40 MHz
wire clk_ram;      // 80 MHz
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_ram),
	.outclk_1(clk_sys),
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

wire         ioctl_wait;
wire         ioctl_upload;
wire   [7:0] ioctl_din;
reg          save = 0;

wire  [31:0] joystick_0, joystick_1;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({14'd0, status[8], direct_video}),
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
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 disk and boot ROM, 1 kind of game (bit 0: the players take turns), 4 saved sectors
reg one_stick = 0;
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_download && ioctl_index[7:0] == 1 && !ioctl_addr[26:0]) one_stick <= ioctl_dout[0];

wire ram_ready;
wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4);
wire reset   = RESET | status[0] | status[11] | buttons[1] | ~pll_locked | loading | ~ram_ready;

wire [7:0] in_p1, in_p2;
wire       test_rd, coin1, coin2, test, pause_btn, pause, stopped;
controls controls
(
	.clk(clk_sys), .reset(reset), .hold(stopped), .one_stick(one_stick),
	.joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]), .osd_test(status[10]), .osd_setup(status[11]), .test_rd(test_rd),
	.in_p1(in_p1), .in_p2(in_p2), .coin1(coin1), .coin2(coin2), .test(test), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
assign pause = (paused | (OSD_STATUS & ~status[13]) | ioctl_upload) & ~reset;

// The programs keep settings and scores on the disk. What they wrote is saved when the menu opens.
reg  osd_old = 0, changed = 0;
wire saved;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	save    <= OSD_STATUS & ~osd_old & changed;
	if (ioctl_upload) changed <= 0;
	else if (saved & ~reset) changed <= 1;
end

// The shorter dots do not all have the same length, so not for the scan doubler
wire  [1:0] shorter = (status[6:4] != 0 || forced_scandoubler) ? 2'd0 : status[25:24];

wire        ce_pix;
wire [11:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

cedarmagnet board
(
	.clk(clk_sys), .clk_ram(clk_ram), .pll_locked(pll_locked), .reset(reset), .pause(pause), .stopped(stopped),
	.dl_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:21]),
	.dl_addr(ioctl_addr[20:0]), .dl_data(ioctl_dout), .dl_wait(ioctl_wait), .ram_ready(ram_ready),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:13]),
	.nv_addr(ioctl_addr[12:0]), .nv_din(ioctl_dout), .nv_q(ioctl_din), .saved(saved),
	.in_p1(in_p1), .in_p2(in_p2), .coin1(coin1), .coin2(coin2), .test(test), .test_rd(test_rd),
	.slow_video(status[8]), .real_speed(status[9]), .turn(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(shorter),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

altddio_out #(
	.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)
) sdramclk (
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_ram), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(248, 12) arcade_video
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
