//============================================================================
//  Arcade: Beam Invader family and Dora-chan for MiSTer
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

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;

// The sound circuit of these boards is not known. The core is silent.
assign AUDIO_L   = 0;
assign AUDIO_R   = 0;
assign AUDIO_S   = 1;
assign AUDIO_MIX = 0;

`include "build_id.v"
localparam CONF_STR = {
	"A.BEAMINV;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"H1O[7],Color Overlay,On,Off;",
	"-;",
	"O[8],Flip Screen (added),Off,On;",
	"O[9],P2 Picture (added),Cocktail,Upright;",
	"H1O[10],P2 Knob,Own,Shared with P1;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[26:25],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"H1O[12:11],Spinner Speed,100%,200%,400%,50%;",
	"H1O[13],Spinner Direction,Normal,Reversed;",
	"H1O[15:14],Pad Speed,Normal,Slow,Fast,Faster;",
	"O[24],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin,Pause;",
	"jn,A,Start,R,Select,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 38.928 MHz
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
wire   [7:0] pot_0, pot_1;
wire   [8:0] spinner_0, spinner_1;
wire  [24:0] ps2_mouse;

reg  [2:0] game = 0;
wire       dora = (game == 3'd3);

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({14'd0, dora, direct_video}),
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
	.paddle_0(pot_0),
	.paddle_1(pot_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 1 number of the game, 254 switches
reg [7:0] dsw = 8'h04;
always @(posedge clk_sys) if (ioctl_wr && !ioctl_addr) begin
	if (ioctl_index[7:0] == 1)   game <= ioctl_dout[2:0];
	if (ioctl_index[7:0] == 254) dsw  <= ioctl_dout;
end

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:1] == 0);

wire        frame, halted;
wire        step = frame & ~halted;       // the pad moves the knob only while the game runs
wire [15:0] joy = joystick_0[15:0] | joystick_1[15:0] | {11'd0, ps2_mouse[0] & ~dora, 4'd0};
wire  [7:0] pos_0, pos_1;

paddle knob_0
(
	.clk(clk_sys), .reset(reset), .frame(step),
	.left(joystick_0[1]), .right(joystick_0[0]), .game(game), .pad_speed(status[15:14]),
	.spinner(spinner_0), .mouse(ps2_mouse), .spin_sens(status[12:11]), .spin_rev(status[13]),
	.stick(stick_0[7:0]), .pot(pot_0), .pos(pos_0)
);

paddle knob_1
(
	.clk(clk_sys), .reset(reset), .frame(step),
	.left(joystick_1[1]), .right(joystick_1[0]), .game(game), .pad_speed(status[15:14]),
	.spinner(spinner_1), .mouse(25'd0), .spin_sens(status[12:11]), .spin_rev(status[13]),
	.stick(stick_1[7:0]), .pot(pot_1), .pos(pos_1)
);

wire [7:0] in0, in1, in2;
controls controls
(
	.game(game), .joy(joy), .pos1(pos_0), .pos2(status[10] ? pos_0 : pos_1), .dsw(dsw),
	.in0(in0), .in1(in1), .in2(in2)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[8];
	if (joy[8] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[24])) & ~reset;

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire  [3:0] lamps;

beaminv_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .int_at(16'd0), .v128_at(16'd0), .game(game),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:15]),
	.rom_addr(ioctl_addr[14:0]), .rom_data(ioctl_dout),
	.dsw(dsw), .in0(in0), .in1(in1), .in2(in2),
	.flip(status[8]), .p2_upright(status[9]), .overlay(~status[7]),
	.h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(status[26:25]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.frame(frame), .halted(halted), .lamps(lamps)
);

assign LED_USER = ioctl_download | (|lamps[1:0]);      // start lamps

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       no_rotate = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (no_rotate ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 13'd3 : 13'd4) : 13'd0;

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

wire rotate_ccw = ~status[8];       // the HDMI picture stays upright with Flip Screen on
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
