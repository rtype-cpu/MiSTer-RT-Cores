//============================================================================
//  Arcade: Galaxy Game (Computer Recreations, Inc., 1971) for MiSTer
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
	"A.GALGAME;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"O[3],Orientation,Vertical (cw),Horizontal;",
	"H0H1O[4],HDMI Rotate,On,Off;",
	"O[5],Picture,Square,Stretched (added);",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Texts,Fit to lines (added),Original size;",
	"O[9],Colour,White,Green (added);",
	"O[11:10],Scandoubler Fx,None,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[12],Stick Up/Down (added),Off,Thrust/Hyperspace;",
	"O[14],Coins Count For,Own side,Both players (added);",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Torpedo,Thrust,Hyperspace,1 Player,2 Players,Coin 10c,Coin 25c,Pause,Gravity Switch,Sun Switch,Speed Switch;",
	"jn,A,B,X,Start,Y,Select,R,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, clk_vid, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 39.583333 MHz
	.outclk_1(clk_vid),      // 79.166667 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr, ioctl_wait;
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
	.status_menumask({14'd0, status[3], direct_video}),
	.forced_scandoubler(forced_scandoubler),
	.direct_video(direct_video),
	.video_rotated(video_rotated),
	.gamma_bus(gamma_bus),

	.ioctl_download(ioctl_download),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index),
	.ioctl_wait(ioctl_wait),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 the program (its assembler listing), 254 switches
reg [7:0] dip = 0;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr == 0) dip <= ioctl_dout;

wire load  = ioctl_download && ioctl_index[7:0] == 0;
wire reset = RESET | status[0] | buttons[1] | load | ~pll_locked;

reg [14:0] j1, j2;
always @(posedge clk_sys) {j1, j2} <= {joystick_0[14:0], joystick_1[14:0]};
wire pause_btn = j1[11] | j2[11];

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire [15:0] sr, coin;
controls controls
(
	.clk(clk_sys), .reset(reset), .joy1(j1), .joy2(j2), .dip(dip[4:0]),
	.updown(status[12]), .both(status[14]), .sr(sr), .coin(coin)
);

wire        pt, done, frame;
wire [11:0] u, v;
wire  [3:0] amp;
board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .turbo(1'b0), .mains(frame & ~pause),
	.load(load), .load_wr(load & ioctl_wr), .load_data(ioctl_dout), .load_wait(ioctl_wait),
	.sr(sr), .coin(coin), .big_text(~status[8]),
	.pt(pt), .u(u), .v(v), .amp(amp), .done(done),
	.io_we(), .io_a(), .io_d(), .iack(), .halted()
);

wire       ce_pix, hblank, vblank, hsync, vsync;
wire [7:0] level;
screen screen
(
	.clk(clk_sys), .reset(~pll_locked), .pt(pt), .u(u), .v(v), .amp(amp), .done(done),
	.horizontal(status[3]), .flip(status[7]), .fill(status[5]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .frame(frame), .level(level), .overflow()
);

// The P31 phosphor of the original display is green
wire [23:0] rgb = status[9] ? {2'b00, level[7:2], level, 2'b00, level[7:2]} : {3{level}};

assign AUDIO_L = 0;                              // the game has no sound
assign AUDIO_R = 0;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar      = status[2:1];
wire no_rotate     = status[3] | status[4] | direct_video;
assign VIDEO_ARX = (!ar) ? (!status[5] ? 13'd1 : no_rotate ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (!status[5] ? 13'd1 : no_rotate ? 13'd3 : 13'd4) : 13'd0;

wire [2:0] fx = status[11:10] ? status[11:10] + 3'd1 : 3'd0;    // without HQ2x
arcade_video #(480, 24) arcade_video
(
	.*,
	.clk_video(clk_vid),
	.RGB_in(rgb),
	.HBlank(hblank),
	.VBlank(vblank),
	.HSync(hsync),
	.VSync(vsync),
	.fx(fx)
);

wire rotate_ccw = 0;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
