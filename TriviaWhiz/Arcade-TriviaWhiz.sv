//============================================================================
//  Arcade: Trivia ? Whiz (Merit) for MiSTer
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
	"A.TRVWZ;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[12],Line Rate,15.8 kHz,16.2 kHz (original);",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"T[8],Books (coins and games);",
	"T[9],Service (clears scores);",
	"-;",
	"R[10],Save scores and books;",
	"O[11],Save when OSD opens,Yes,No;",
	"-;",
	"R[0],Reset;",
	"J1,Answer A,Answer B,Answer C,Answer D,Answer E,Coin 1,Coin 2,Pause,Books,Service;",
	"jn,A,B,X,Y,R,Select,Start,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 40 MHz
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
wire         ioctl_upload;
wire         ioctl_upload_req;
wire   [7:0] ioctl_din;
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
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(ioctl_upload_req),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 1 key of the question board, 4 battery RAM, 254 switches
reg [7:0] dsw = 8'hFE;
reg [3:0] key = 4'd2;
always @(posedge clk_sys) if (ioctl_wr && ioctl_download && ioctl_addr == 0) begin
	if (ioctl_index[7:0] == 254) dsw <= ioctl_dout;
	if (ioctl_index[7:0] == 1)   key <= ioctl_dout[3:0];
end

wire rom_load = ioctl_download && ioctl_index[7:0] == 0;
wire nv_load  = ioctl_download && ioctl_index[7:0] == 4;
wire reset    = RESET | status[0] | buttons[1] | ~pll_locked | rom_load | nv_load;

// Books and Service in the menu: one press for each change
reg books_old = 0, test_old = 0, books_tap = 0, test_tap = 0;
always @(posedge clk_sys) begin
	books_old <= status[8];
	test_old  <= status[9];
	books_tap <= status[8] ^ books_old;
	test_tap  <= status[9] ^ test_old;
end

wire [7:0] in0, in1, in2;
wire       pause_btn, lockout, poll;
controls controls
(
	.clk(clk_sys), .reset(reset), .poll(poll), .books_tap(books_tap), .service_tap(test_tap),
	.joy1(joystick_0[13:0]), .joy2(joystick_1[13:0]),
	.upright(dsw[6]), .lockout(lockout),
	.in0(in0), .in1(in1), .in2(in2), .pause(pause_btn)
);

wire standing, saving;
reg  paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13]) | saving) & ~reset;

// The battery RAM is written to the SD card from the menu, but only once the machine stands still
reg  osd_old = 0, save_old = 0;
always @(posedge clk_sys) begin
	osd_old  <= OSD_STATUS;
	save_old <= status[10];
end
saver saver
(
	.clk(clk_sys), .reset(reset), .start((OSD_STATUS & ~osd_old & ~status[11]) | (status[10] & ~save_old)),
	.standing(standing), .upload(ioctl_upload), .req(ioctl_upload_req), .hold(saving)
);

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

trivia_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .as_mame(1'b0), .key(key),
	.rom_wr(ioctl_wr && rom_load && !ioctl_addr[26:19]), .rom_addr(ioctl_addr[18:0]), .rom_data(ioctl_dout),
	.in0(in0), .in1(in1), .in2(in2), .dsw(dsw), .lockout(lockout), .poll(poll), .still(standing),
	.osd_flip(status[7]), .longer(~status[12]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.nv_wr(ioctl_wr && nv_load && !ioctl_addr[26:11]), .nv_addr(ioctl_addr[10:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 0;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(512, 24) arcade_video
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
