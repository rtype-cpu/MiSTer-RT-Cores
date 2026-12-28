//============================================================================
//  Arcade: Koi Koi and Koi Koi Part 2 (1982) for MiSTer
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
	"A.KOIKOI;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Play Card,Draw,Yes / Koi,No / Take Score,Double Up,Small,Big,Start 1P,Coin 1,Start 2P / Bet,Coin 2,Coin 3,Change Side,Credit Out,Books,Key Test,Memory Test,Pause;",
	"jn,A,B,X,Y,L,,,Start,Select,R;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 46.405 MHz, three times the crystal
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_upload, ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, ioctl_din;
wire  [15:0] ioctl_index;
reg          save = 0;

wire  [31:0] joystick_0, joystick_1;
wire  [10:0] ps2_key;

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
	.ioctl_upload_req(save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.ps2_key(ps2_key)
);

////////////////////   GAME   /////////////////////

// Index 0 program, tiles and colour table, 1 which of the two games, 4 battery memory of Koi Koi, 254 the eight switches
reg [7:0] dsw = 8'h05;
reg       part2 = 1;
always @(posedge clk_sys) if (ioctl_wr) begin
	if (ioctl_index[7:0] == 254 && ioctl_addr == 0) dsw <= ioctl_dout;
	if (ioctl_index[7:0] == 1   && ioctl_addr == 0) part2 <= ioctl_dout[0];
end

// The switches arrive a moment after the ROM: the board starts 90 ms after the last file, with the right ones
wire loading = ioctl_download && (ioctl_index[7:0] < 2 || ioctl_index[7:0] == 4);
reg [22:0] after = 0;
always @(posedge clk_sys) after <= loading ? 23'd0 : after + {22'd0, ~after[22]};
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | loading | ~after[22];

wire [7:0] key_row, in_sys;
wire [4:0] in_key;
wire [3:0] mark1, mark2;
wire       pause_btn, opposite;
controls controls
(
	.clk(clk_sys), .part2(part2), .joy1(joystick_0[21:0]), .joy2(joystick_1[21:0]), .ps2_key(ps2_key), .opposite(opposite),
	.key_row(key_row), .in_key(in_key), .in_sys(in_sys), .mark1(mark1), .mark2(mark2), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13]) | ioctl_upload) & ~reset;

// What Koi Koi changed in its battery memory is saved when the menu opens
reg  osd_old = 0, changed = 0;
wire nv_changed;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	save    <= OSD_STATUS & ~osd_old & changed;
	if (ioctl_upload) changed <= 0;
	else if (nv_changed) changed <= 1;
end

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;

koikoi_board board
(
	.clk(clk_sys), .reset(reset), .pause_in(pause), .as_mame(1'b0), .cpu_fast(1'b0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:15]), .rom_addr(ioctl_addr[14:0]), .rom_data(ioctl_dout),
	.in_dsw(dsw), .in_sys(in_sys), .in_key(in_key), .key_row(key_row), .counter(),
	.battery(~part2), .nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:10]), .nv_addr(ioctl_addr[9:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din), .nv_changed(nv_changed),
	.turn(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]), .mark1(mark1), .mark2(mark2), .opposite(opposite),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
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
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
