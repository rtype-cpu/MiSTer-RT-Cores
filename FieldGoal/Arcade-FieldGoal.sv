//============================================================================
//  Arcade: Field Goal (Taito, 1979) for MiSTer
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
	"A.FIELDGOAL;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-4,-3,-2,-1;",
	"-;",
	"O[9:8],Spinner Speed,100%,200%,400%,50%;",
	"O[10],Spinner Direction,Normal,Reversed;",
	"O[12:11],Pad Speed,Normal,Slow,Fast,Faster;",
	"O[14],P2 Controls,Own,Shared with P1;",
	"-;",
	"O[15],Processor Clock,1.44 MHz,1.01 MHz (as in MAME);",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Start 1P,Start 2P,Coin,Tilt,Pause;",
	"jn,Start,X,Select,Y,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 40.26 MHz, four times the crystal of the board
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire  [15:0] ioctl_index;

wire  [31:0] joystick_0, joystick_1;
wire  [15:0] stick0, stick1;
wire   [7:0] pot0, pot1;
wire   [8:0] spin0, spin1;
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

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_l_analog_0(stick0),
	.joystick_l_analog_1(stick1),
	.paddle_0(pot0),
	.paddle_1(pot1),
	.spinner_0(spin0),
	.spinner_1(spin1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 program and picture ROMs, 254 switches (as the bits of the inputs F2 and F3)
reg [7:0] dsw1 = 8'h5D, dsw2 = 8'h31;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) begin
	if (ioctl_addr == 0) dsw1 <= ioctl_dout;
	if (ioctl_addr == 1) dsw2 <= ioctl_dout;
end

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

// Joystick: 0 right, 1 left, 4 and 5 start, 6 coin, 7 tilt, 8 pause
reg [8:0] j1, j2;
always @(posedge clk_sys) {j1, j2} <= {joystick_0[8:0], joystick_1[8:0]};
wire [8:0] joy = j1 | j2;

reg pause_on = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[8];
	if (joy[8] & ~pause_old) pause_on <= ~pause_on;
	if (reset) pause_on <= 0;
end
wire pause = (pause_on | (OSD_STATUS & ~status[13])) & ~reset;

wire       paused;                       // the board stands still, always for whole pictures
wire       coin;
coin_pulse coin_pulse (.clk(clk_sys), .reset(reset), .pause(paused), .press(joy[6]), .coin(coin));

wire       frame, shared = status[14];
wire [7:0] pos1, pos2;
knob knob1
(
	.clk(clk_sys), .reset(reset), .frame(frame & ~paused), .left(j1[1]), .right(j1[0]), .pad_speed(status[12:11]),
	.spinner(spin0), .mouse(ps2_mouse), .spin_sens(status[9:8]), .spin_rev(status[10]), .stick(stick0[7:0]), .pot(pot0), .pos(pos1)
);
knob knob2
(
	.clk(clk_sys), .reset(reset), .frame(frame & ~paused), .left(j2[1]), .right(j2[0]), .pad_speed(status[12:11]),
	.spinner(spin1), .mouse(25'd0), .spin_sens(status[9:8]), .spin_rev(status[10]), .stick(stick1[7:0]), .pot(pot1), .pos(pos2)
);
// The game has its low values at the right. On a table the program itself turns the side for player 2
wire [8:0] mir1 = 9'd294 - pos1, mir2 = 9'd294 - pos2;
wire [7:0] pad1 = mir1[7:0];
wire [7:0] pad2 = shared ? mir1[7:0] : mir2[7:0];

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;
wire  [3:0] vp = status[23:20];

fgoal_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .paused(paused), .slow(status[15]),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:14]), .rom_addr(ioctl_addr[13:0]), .rom_data(ioctl_dout),
	.in0({~joy[7], dsw1[6:0]}), .in1({dsw2[6:4], ~joy[5], ~joy[4], ~coin, dsw2[0]}), .pad1(pad1), .pad2(pad2),
	.flip(status[7]), .h_adj(status[19:16]), .v_adj({vp[3], vp[3] | vp[2], vp[1:0]}),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .frame(frame),
	.audio(audio), .sim_ce(1'b0), .sim_irq(1'b0), .sim_v128(1'b0)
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
wire rotate_ccw = status[7];   // the HDMI picture stays upright with Flip Screen on
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
