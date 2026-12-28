//============================================================================
//  Arcade: Epos Tristar for MiSTer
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
	"A.EPOSTRISTAR;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"H1O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"h1O[8],Save memory,On OSD open,Off;",
	"h1T[9],Save memory now;",
	"h1-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Start 1P,Start 2P,Coin,Test,Pause;",
	"jn,A,B,Start,R,Select,,L;",
	"V,v",`BUILD_DATE
};

////////////////////   HPS   //////////////////////

wire         clk_sys, pll_locked;

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_upload, ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, nv_q;
wire  [15:0] ioctl_index;
reg          nv_save = 0;

wire  [31:0] joystick_0, joystick_1;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({14'd0, t9000, direct_video}),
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
	.ioctl_upload_req(nv_save),
	.ioctl_wait(ioctl_upload & ~stopped),
	.ioctl_upload_index(8'd4),
	.ioctl_din(nv_q),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 program and colours, 1 board settings, 4 saved memory, 254 switches.
//   index 1: bit 0 Tristar 9000, bit 1 The Dealer's buttons, bit 2 no up and
//   down, bits 7-6 the two fixed bits of port 1
reg [7:0] mod = 8'hC0, dsw = 8'h00;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 1   && !ioctl_addr) mod <= ioctl_dout;
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr) dsw <= ioctl_dout;
end
wire t9000 = mod[0];

wire clk_busy;
reg  board_clk = 0;
wire reset = RESET | status[0] | buttons[1] | ioctl_download | clk_busy | (board_clk != t9000);

wire nv_dirty;
reg  dirty = 0, osd_old = 0, now_old = 0;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	now_old <= status[9];
	nv_save <= 0;
	if (nv_dirty) dirty <= 1;
	if (t9000 && ((OSD_STATUS && !osd_old && dirty && !status[8]) || (status[9] && !now_old))) begin
		nv_save <= 1;
		dirty   <= 0;
	end
	if (ioctl_download && ioctl_index[7:0] == 0) dirty <= 0;
end

wire [31:0] joy = joystick_0 | joystick_1;
wire [7:0] in_system, in_a, in_b;
wire       pause_btn;
controls controls
(
	.mod(mod),
	.joy(joy[15:0]), .joy_1(joystick_1[9:0]),
	.in_system(in_system), .in_a(in_a), .in_b(in_b), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
// The board also stands still while its memory is saved.
wire stopped;
wire pause = (paused | (OSD_STATUS & ~status[13]) | ioctl_upload) & ~reset;

wire        brd_ce;
wire [23:0] brd_rgb;
wire        brd_hblank, brd_vblank, brd_hsync, brd_vsync;
wire [15:0] audio;

tristar_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .stopped(stopped), .t9000(t9000), .no_wait(1'b0),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:16]),
	.rom_addr(ioctl_addr[15:0]), .rom_data(ioctl_dout),
	.dsw(dsw), .in_system(in_system), .in_a(in_a), .in_b(in_b), .lamps(),
	.osd_flip(status[7] & ~t9000), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(brd_ce), .rgb(brd_rgb), .hblank(brd_hblank), .vblank(brd_vblank), .hsync(brd_hsync), .vsync(brd_vsync),
	.audio(audio),
	.nv_addr(ioctl_addr[11:0]), .nv_din(ioctl_dout), .nv_we(ioctl_wr && ioctl_index[7:0] == 4 && !ioctl_addr[26:12]),
	.nv_dout(nv_q), .nv_dirty(nv_dirty)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   CLOCK   ////////////////////

// The clock changes only once the files have been read, so that no byte is lost.
reg [20:0] quiet = 0;
always @(posedge clk_sys) begin
	if (ioctl_download) quiet <= 0;
	else if (~&quiet) quiet <= quiet + 1'd1;
	else board_clk <= t9000;
end

clock clock
(
	.clk_50(CLK_50M),
	.t9000(board_clk),
	.clk(clk_sys),           // 44 MHz, Tristar 9000: 44.2368 MHz
	.locked(pll_locked),
	.busy(clk_busy)
);

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

// The scandoubler needs pixels of one length, so it gets the picture as it is.
wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
shorter_picture shorter_picture
(
	.clk(clk_sys),
	.mode((forced_scandoubler | (|status[6:4])) ? 2'd0 : status[25:24]),
	.ce_in(brd_ce), .rgb_in(brd_rgb), .hblank_in(brd_hblank), .vblank_in(brd_vblank), .hsync_in(brd_hsync), .vsync_in(brd_vsync),
	.ce(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

arcade_video #(272, 24) arcade_video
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
