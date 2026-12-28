//============================================================================
//  Arcade: R2D Tank for MiSTer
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
	"A.R2DTANK;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"T[9],Test Switch (attract mode);",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause;",
	"jn,A,Start,R,Select,X,Y,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 44.8 MHz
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

// Index 0 ROMs, 4 coin counters, 254 switches
reg [7:0] dsw_a = 8'h2F, dsw_b = 8'h00, dsw_c = 8'hFF;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:2]) case (ioctl_addr[1:0])
		0: dsw_a <= ioctl_dout;
		1: dsw_b <= ioctl_dout;
		2: dsw_c <= ioctl_dout;
		default: ;
	endcase
end

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire [6:0] in0;
wire [7:0] in1;
wire       pause_btn;
controls controls
(
	.joy0(joystick_0[11:0]), .joy1(joystick_1[11:0]), .table_cab(~dsw_a[5]),
	.in0(in0), .in1(in1), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
// it also stands while the coin counters are read, so that all 8 bytes are of one moment
wire pause = (paused | (OSD_STATUS & ~status[13]) | ioctl_upload) & ~reset;

// the test switch: held for a quarter second after the menu line is chosen
reg [23:0] test_cnt = 0;
reg        test_old = 0;
always @(posedge clk_sys) begin
	test_old <= status[9];
	if (status[9] & ~test_old) test_cnt <= 24'd11200000;
	else if (test_cnt != 0 && !pause) test_cnt <= test_cnt - 1'd1;
end

// the coin counters are saved when the menu opens
wire nv_change;
reg  nv_dirty = 0, osd_old = 0;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	ioctl_upload_req <= 0;
	if (nv_change) nv_dirty <= 1;
	if (OSD_STATUS & ~osd_old & (nv_dirty | nv_change)) begin nv_dirty <= 0; ioctl_upload_req <= 1; end
end

wire        ce_pix;
wire  [2:0] rgb3;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:14]),
	.rom_addr(ioctl_addr[13:0]), .rom_data(ioctl_dout),
	.dsw_a(dsw_a), .dsw_b(dsw_b), .dsw_c(dsw_c), .in0(in0), .in1(in1), .test(test_cnt != 0), .coin_short(1'b1),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:3]),
	.nv_addr(ioctl_addr[2:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din), .nv_change(nv_change),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .rgb(rgb3), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);
wire [23:0] rgb = {{8{rgb3[2]}}, {8{rgb3[1]}}, {8{rgb3[0]}}};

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
