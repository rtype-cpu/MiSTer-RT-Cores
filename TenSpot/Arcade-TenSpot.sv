//============================================================================
//  Arcade: Thomas Automatics Ten Spot for MiSTer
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
	"A.TENSPOT;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[7],Flip Screen (added),Off,On;",
	"O[6:4],Scandoubler Fx,None,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[8],Show Game Name (added),After a change,Off;",
	"O[9],Fire picks next game (added),Off,On;",
	"O[10],Processor waits for video,On,Off (as MAME);",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Shield,Start 1P,Start 2P,Coin 1,Coin 2,Next Game,Pause;",
	"jn,A,B,Start,R,Select,X,Y,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 36.864 MHz
wire clk_vid;      // 73.728 MHz
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.outclk_1(clk_vid),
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
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches: 6 for each of the ten games
reg [63:0] dsw = 64'h0310410410410400;
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:3]) dsw[{ioctl_addr[2:0], 3'd0} +: 8] <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire [7:0] in0, in1;
wire [1:0] coin, start;
wire       next, pause_btn, frame, halt;
wire [3:0] game;
controls controls
(
	.clk(clk_sys), .reset(reset), .frame(frame), .halt(halt), .game(game), .fire_next(status[9]),
	.joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]),
	.in0(in0), .in1(in1), .coin(coin), .start(start), .next(next), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_out;
wire [23:0] rgb_s;
wire        hb_s, vb_s, hs_s, vs_s;
wire [15:0] audio;

tenspot_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .waits(~status[10]), .turn(status[7]), .names(~status[8]),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:18]),
	.rom_addr(ioctl_addr[17:0]), .rom_data(ioctl_dout),
	.dsw(dsw[59:0]), .in0(in0), .in1(in1), .coin(coin), .start(start), .next(next),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.solo(1'b0), .solo_game(4'd0), .solo_in(24'd0), .cmp(1'b0), .star_at(17'd0),
	.ce_out(ce_out), .rgb(rgb_s), .hblank(hb_s), .vblank(vb_s), .hsync(hs_s), .vsync(vs_s),
	.audio(audio), .frame(frame), .halt(halt), .game(game), .coin_count()
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

// The stars are a third of a pixel wide, so the picture goes out with 768 values per line,
// 18.432 million per second. The scan doubler wants four clocks for each: twice the clock.
reg         tog = 0, tog2 = 0, ce_pix = 0;
reg  [23:0] rgb;
reg         hblank, vblank, hsync, vsync;
always @(posedge clk_vid) begin
	tog <= ce_out; tog2 <= tog;
	ce_pix <= tog ^ tog2;
	if (tog ^ tog2) begin rgb <= rgb_s; {hblank, vblank, hsync, vsync} <= {hb_s, vb_s, hs_s, vs_s}; end
end

wire [2:0] fx = (status[5:4] == 0) ? 3'd0 : {1'b0, status[5:4]} + 3'd1;     // HQ2x is left out
arcade_video #(768, 24) arcade_video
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

wire no_rotate  = horizontal;
wire rotate_ccw = ~status[7];   // the picture stays upright on HDMI with Flip Screen on
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
