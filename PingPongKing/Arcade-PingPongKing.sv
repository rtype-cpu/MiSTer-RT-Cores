//============================================================================
//  Arcade: Taito Ping-Pong King for MiSTer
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
	"A.PPKING;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"O[14],Speech filter (sister board),Off,On;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Start 1P,Start 2P,Coin 1,Coin 2,Pause;",
	"jn,A,B,Start,R,Select,X,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 48 MHz
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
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
wire         ioctl_upload;
wire   [7:0] ioctl_din;
reg          ioctl_upload_req = 0;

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
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(ioctl_upload_req),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),
	.ioctl_rd(),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 saved memory, 254 switches
reg [7:0] sw1 = 8'h0F, sw2 = 8'h0F, sw3 = 8'h00;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:2]) case (ioctl_addr[1:0])
	0: sw1 <= ioctl_dout;
	1: sw2 <= ioctl_dout;
	2: sw3 <= ioctl_dout;
	default: ;
endcase

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4));

wire [5:0] in_sys, in_p1, in_p2;
wire       coin_a, coin_b, ce_cpu, pause_btn;
controls controls
(
	.clk(clk_sys), .ce(ce_cpu), .reset(reset), .joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]),
	.in_sys(in_sys), .in_p1(in_p1), .in_p2(in_p2), .coin_a(coin_a), .coin_b(coin_b), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

// The memory with the battery (scores, books) is saved when the menu opens. It is
// sent before the game starts, or while the game stands still.
wire nv_change, vblank;
reg  nv_dirty = 0, osd_old = 0, vb_old = 0, nv_wait = 0;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	ioctl_upload_req <= 0;
	if (nv_change) nv_dirty <= 1;
	if (OSD_STATUS & ~osd_old & nv_dirty) begin nv_dirty <= 0; nv_wait <= 1; end
	vb_old <= vblank;
	if (nv_wait & vblank & ~vb_old) begin nv_wait <= 0; ioctl_upload_req <= 1; end     // the pause has started
end
wire nv_load = ioctl_download && ioctl_index[7:0] == 4;

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, hsync, vsync;
wire [15:0] audio;

ppking_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:18]),
	.rom_addr(ioctl_addr[17:0]), .rom_data(ioctl_dout),
	.sw1(sw1[4:0]), .sw2(sw2[4:0]), .sw3(sw3), .in_sys(in_sys), .in_p1(in_p1), .in_p2(in_p2), .coin_a(coin_a), .coin_b(coin_b), .filter(status[14]),
	.nv_wr(ioctl_wr && nv_load && !ioctl_addr[26:10]), .nv_addr(ioctl_addr[9:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din), .nv_change(nv_change),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .ce_cpu(ce_cpu), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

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
wire rotate_ccw = sw3[4];      // upright on HDMI with the switch for a turned picture, too
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
