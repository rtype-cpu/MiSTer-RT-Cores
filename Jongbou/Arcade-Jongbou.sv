//============================================================================
//  Arcade: Mahjong Block Jongbou for MiSTer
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
	"A.JONGBOU;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[14],Flip Screen (added),Off,On;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"O[8:7],Pad Speed,4,6,8,3;",
	"O[10:9],Spinner/Mouse Speed,1x,2x,4x,0.5x;",
	"O[11],Spinner/Mouse Direction,Normal,Reverse;",
	"O[12],Player 2 Controls,Own,Same as Player 1;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Shot,Start 1P,Start 2P,Coin 1,Coin 2,Pause;",
	"jn,A,Start,R,Select,Y,L;",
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

wire  [31:0] joystick_0, joystick_1;
wire  [15:0] stick_0, stick_1;
wire   [7:0] paddle_0, paddle_1;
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
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index),
	.ioctl_wait(1'b0),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_l_analog_0(stick_0),
	.joystick_l_analog_1(stick_1),
	.paddle_0(paddle_0),
	.paddle_1(paddle_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 1 number of the game, 254 switches
reg [7:0] dsw  = 8'hC0;
reg       set2 = 0;
always @(posedge clk_sys) if (ioctl_wr && !ioctl_addr[26:0]) begin
	if (ioctl_index[7:0] == 254) dsw  <= ioctl_dout;
	if (ioctl_index[7:0] == 1)   set2 <= ioctl_dout[0];
end

wire loading = ioctl_download && ioctl_index[7:0] == 0;
wire reset   = RESET | status[0] | buttons[1] | ~pll_locked;

// 0 right, 1 left, 4 shot, 5 start 1, 6 start 2, 7 coin 1, 8 coin 2, 9 pause.
// The board has no service or tilt switch and no coin lockout.
wire [9:0] j0 = joystick_0[9:0], j1 = joystick_1[9:0], j = j0 | j1;
wire       same = status[12];
wire       vbl_tick;
wire [3:0] dial1, dial2;
dial dial_1
(
	.clk(clk_sys), .reset(reset | loading), .pause(pause), .frame(vbl_tick), .left(j0[1]), .right(j0[0]), .pad_speed(status[8:7]),
	.stick(stick_0[7:0]), .pot(paddle_0), .spin(spinner_0), .mouse(ps2_mouse), .spin_sens(status[10:9]), .reverse(status[11]), .count(dial1)
);
dial dial_2
(
	.clk(clk_sys), .reset(reset | loading), .pause(pause), .frame(vbl_tick), .left(j1[1]), .right(j1[0]), .pad_speed(status[8:7]),
	.stick(stick_1[7:0]), .pot(paddle_1), .spin(spinner_1), .mouse(ps2_mouse), .spin_sens(status[10:9]), .reverse(status[11]), .count(dial2)
);
// The left mouse button shoots as well
wire shot1 = j0[4] | ps2_mouse[0];
wire shot2 = same ? shot1 : j1[4] | ps2_mouse[0];

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= j[9];
	if (j[9] & ~pause_old) paused <= ~paused;
	if (reset | loading) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset & ~loading;

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

jongbou_board board
(
	.clk(clk_sys), .reset(reset), .loading(loading), .pause(pause), .set2(set2), .mame(1'b0),
	.rom_wr(ioctl_wr && loading && ioctl_addr[26:0] < 27'h5A500), .rom_addr(ioctl_addr[18:0]), .rom_data(ioctl_dout),
	.dsw(dsw), .buttons({shot2, shot1, j[6], j[5]}), .dial1(dial1), .dial2(same ? dial1 : dial2), .coin(j[8:7]),
	.flip(status[14]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.vbl_tick(vbl_tick), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);

// No SDRAM is needed
assign SDRAM_DQ = 'Z;
assign {SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH} = '0;
assign {SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = '1;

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
wire rotate_ccw = 0;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
