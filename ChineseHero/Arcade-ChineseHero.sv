//============================================================================
//  Arcade: Chinese Hero for MiSTer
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
	"A.CHINESEHERO;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[8],Shorter Picture (added),Off,On;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Button 3,Button 4,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause;",
	"jn,A,B,X,Y,Start,R,Select,,,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire        clk_sys;      // 49.152 MHz as compiled, 48 MHz for Dynamic Ski
wire        pll_locked;
wire [63:0] reconfig_to_pll, reconfig_from_pll;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.locked(pll_locked),
	.reconfig_to_pll(reconfig_to_pll),
	.reconfig_from_pll(reconfig_from_pll)
);

wire        cfg_waitrequest, cfg_write;
wire  [5:0] cfg_address;
wire [31:0] cfg_data;
pll_cfg pll_cfg
(
	.mgmt_clk(CLK_50M),
	.mgmt_reset(0),
	.mgmt_waitrequest(cfg_waitrequest),
	.mgmt_read(0),
	.mgmt_readdata(),
	.mgmt_write(cfg_write),
	.mgmt_address(cfg_address),
	.mgmt_writedata(cfg_data),
	.reconfig_to_pll(reconfig_to_pll),
	.reconfig_from_pll(reconfig_from_pll)
);

pll_rate pll_rate
(
	.clk(CLK_50M),
	.want_18m(~ski),
	.hold(ioctl_download),
	.waitrequest(cfg_waitrequest),
	.write(cfg_write),
	.address(cfg_address),
	.data(cfg_data)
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

// Index 0 ROMs, 254 switches, 1 game: 0 Chinese Hero, 1 Dynamic Ski
reg       ski = 0;
reg [7:0] dsw = 8'h01;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 1   && !ioctl_addr) ski <= ioctl_dout[0];
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr) dsw <= ioctl_dout;
end

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire [7:0] in_system, in_p1, in_p2;
wire       pause_btn;
controls controls
(
	.ski(ski), .joy_0(joystick_0[13:0]), .joy_1(joystick_1[13:0]),
	.in_system(in_system), .in_p1(in_p1), .in_p2(in_p2), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

wire        b_ce, b_hblank, b_vblank, b_hsync, b_vsync;
wire [23:0] b_rgb;
board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .ski(ski),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:18]),
	.rom_addr(ioctl_addr[17:0]), .rom_data(ioctl_dout),
	.dsw(dsw), .in_system(in_system), .in_p1(in_p1), .in_p2(in_p2),
	.osd_flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(b_ce), .rgb(b_rgb), .hblank(b_hblank), .vblank(b_vblank), .hsync(b_hsync), .vsync(b_vsync),
	.audio(audio)
);

short_picture short_picture
(
	.clk(clk_sys), .on(status[8]),
	.ce_in(b_ce), .rgb_in(b_rgb), .hblank_in(b_hblank), .vblank_in(b_vblank), .hsync_in(b_hsync), .vsync_in(b_vsync),
	.ce_out(ce_pix), .rgb_out(rgb), .hblank_out(hblank), .vblank_out(vblank), .hsync_out(hsync), .vsync_out(vsync)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(288, 24) arcade_video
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
