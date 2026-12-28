//============================================================================
//  Arcade: Time Attacker for MiSTer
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
	"A.TATTACK;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Background,Blue,Black;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P2,Bat Controls;",
	"P2O[10:9],Spinner Speed,Normal,Half,Double,Quadruple;",
	"P2O[11],Spinner Direction,Normal,Reverse;",
	"P2O[15:14],Pad Speed,Normal,Slow,Fast;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Serve,Start 1P,Start 2P,Coin,Pause;",
	"jn,A,Start,R,Select,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 32 MHz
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
	.joystick_1(joystick_1),
	.joystick_l_analog_0(stick_0),
	.joystick_l_analog_1(stick_1),
	.paddle_0(paddle_0),
	.paddle_1(paddle_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches
reg [7:0] sw[3];
initial begin sw[0] = 8'hDF; sw[1] = 8'hFD; sw[2] = 8'h01; end
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr < 3) sw[ioctl_addr[1:0]] <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire        frame, player2_side;
wire  [7:0] bat1, bat2;
bat_input bat_1
(
	.clk(clk_sys), .reset(reset), .frame(frame),
	.spinner(spinner_0), .paddle(paddle_0), .stick(stick_0[7:0]), .left(joystick_0[1]), .right(joystick_0[0]),
	.spin_speed(status[10:9]), .spin_reverse(status[11]), .pad_speed(status[15:14]), .pos(bat1)
);
bat_input bat_2
(
	.clk(clk_sys), .reset(reset), .frame(frame),
	.spinner(spinner_1), .paddle(paddle_1), .stick(stick_1[7:0]), .left(joystick_1[1]), .right(joystick_1[0]),
	.spin_speed(status[10:9]), .spin_reverse(status[11]), .pad_speed(status[15:14]), .pos(bat2)
);

// Joystick: right, left, down, up, serve, start 1, start 2, coin, pause.
// On a table cabinet each side has its own serve button and knob
wire [31:0] joy   = joystick_0 | joystick_1;
wire        serve = player2_side ? joystick_1[4] : sw[0][5] ? joystick_0[4] : joy[4];

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[8];
	if (joy[8] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_pix, grey;
wire  [2:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:13]),
	.rom_addr(ioctl_addr[12:0]), .rom_data(ioctl_dout),
	.dsw1(sw[0]), .dsw2(sw[1]), .in_c000({joy[7], joy[5], joy[6], serve}), .medal(sw[2][0]),
	.bat1(bat1), .bat2(bat2), .player2_side(player2_side),
	.osd_flip(status[7]), .black_bg(status[8]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.mame(1'b0), .mame_irq(1'b0),
	.ce_pix(ce_pix), .rgb(rgb), .grey(grey), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.frame(frame), .audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(200, 24) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in(grey ? 24'h808080 : {{8{rgb[2]}}, {8{rgb[1]}}, {8{rgb[0]}}}),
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
