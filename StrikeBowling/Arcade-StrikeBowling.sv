//============================================================================
//  Arcade: Strike Bowling for MiSTer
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
	"A.STRIKEBOWLING;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Outer Edges,Hidden,Shown;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[11:10],Ball Speed,Normal,Fast,Faster,Slow;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Button,Start 1P,Start 2P,Coin,Service,Pause;",
	"jn,A,Start,R,Select,X,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 39.936 MHz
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
wire  [15:0] stick_0, stick_1;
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
	.joystick_l_analog_0(stick_0),
	.joystick_l_analog_1(stick_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 program, pictures and colours, 254 switches
reg [7:0] dsw[2] = '{8'h00, 8'h01};
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) dsw[ioctl_addr[0]] <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | (ioctl_download && ioctl_index[7:0] == 0) | ~pll_locked;

wire ce_pix, cpu_f1, cpu_f2, ce_ay;
clocks clocks (.clk(clk_sys), .pause(pause), .ce_pix(ce_pix), .cpu_f1(cpu_f1), .cpu_f2(cpu_f2), .ce_ay(ce_ay));

reg vblank_old;
always @(posedge clk_sys) vblank_old <= vblank;

wire [7:0] in0, in1, ball_x, ball_y, system;
wire       pause_btn;
controls controls
(
	.clk(clk_sys), .frame(vblank & ~vblank_old), .reset(reset), .hold(pause),
	.joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]), .stick_0(stick_0), .stick_1(stick_1), .mouse(ps2_mouse),
	.speed(status[11:10]), .cocktail(~dsw[1][0]), .player2(system[0]), .slot2(dsw[1][1]), .coin_ok(system[2]),
	.in0(in0), .in1(in1), .ball_x(ball_x), .ball_y(ball_y), .pause(pause_btn)
);

// The pause begins and ends at the same place of the picture, so the program
// sees no missing or extra interrupt.
reg  paused = 0, pause_old = 0, pause = 0;
wire hold_point;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (hold_point) pause <= paused | (OSD_STATUS & ~status[13]);
	if (reset) {paused, pause} <= 0;
end

wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire  [9:0] sound;

strikebowling_board board
(
	.clk(clk_sys), .ce_pix(ce_pix), .cpu_f1(cpu_f1), .cpu_f2(cpu_f2), .ce_ay(ce_ay), .reset(reset),
	.pause(pause), .hold_point(hold_point),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:15]),
	.rom_addr(ioctl_addr[14:0]), .rom_data(ioctl_dout),
	.in0(in0), .in1(in1), .dsw0(dsw[0]), .dsw1(dsw[1]), .ball_x(ball_x), .ball_y(ball_y), .system(system), .sounds(),
	.osd_flip(status[7]), .wide(status[8]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(sound)
);

wire [15:0] audio = pause ? 16'd0 : {1'b0, sound, 5'd0};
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
