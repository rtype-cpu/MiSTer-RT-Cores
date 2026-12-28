//============================================================================
//  Arcade: Dai 3 Wakusei, Warp-1 and Runaway for MiSTer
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
	"A.DAI3WAKUSEI;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Player 2 picture,Turned (cocktail),Upright (added);",
	"H1O[9],Runaway colours,From the flyer,As MAME;",
	"P1,CRT Picture;",
	"P1O[10],Shorter Picture (added),Off,On;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin,Test,Pause;",
	"jn,A,Start,R,Select,,L;",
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

wire         ioctl_download, ioctl_wr;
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
	.status_menumask({14'd0, ~mod[3], direct_video}),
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

// Index 0 program, 1 board settings, 254 switches.
//   index 1: first byte bit 0 no colours, bit 1 Warp-1 protection, bit 2 the
//   picture is upright when turned (Taito's Warp-1), bit 3 Runaway's colours, second and third
//   byte the active low bits of the two input ports
reg [7:0] mod = 0, in0_low = 0, in1_low = 0, dsw = 0;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 1) case (ioctl_addr)
		27'd0: mod     <= ioctl_dout;
		27'd1: in0_low <= ioctl_dout;
		27'd2: in1_low <= ioctl_dout;
		default: ;
	endcase
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr) dsw <= ioctl_dout;
end

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

wire [31:0] joy = joystick_0 | joystick_1;
wire  [7:0] in0, in1;
controls controls
(
	.joy(joy[15:0]), .dsw(dsw), .in0_low(in0_low), .in1_low(in1_low), .in0(in0), .in1(in1)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[9];
	if (joy[9] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_board;
wire [23:0] rgb_board;
wire        hb_board, vb_board, hs_board, vs_board;
wire [15:0] audio;

siv01_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.black_white(mod[0]), .protection(mod[1]), .runaway(mod[3] & ~status[9]), .upright(status[8]), .osd_flip(status[7]),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:13]),
	.rom_addr(ioctl_addr[12:0]), .rom_data(ioctl_dout),
	.in0(in0), .in1(in1), .white_dip(|dsw[1:0]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_board), .rgb(rgb_board), .hblank(hb_board), .vblank(vb_board), .hsync(hs_board), .vsync(vs_board),
	.audio(audio)
);

wire       ce_pix;
wire [2:0] color;
wire       hblank, vblank, hsync, vsync;
short_picture short_picture
(
	.clk(clk_sys), .enable(status[10]),
	.ce_in(ce_board), .color_in({rgb_board[16], rgb_board[8], rgb_board[0]}),
	.hblank_in(hb_board), .vblank_in(vb_board), .hsync_in(hs_board), .vsync_in(vs_board),
	.ce_out(ce_pix), .color_out(color),
	.hblank_out(hblank), .vblank_out(vblank), .hsync_out(hsync), .vsync_out(vsync)
);
wire [23:0] rgb = {{8{color[2]}}, {8{color[1]}}, {8{color[0]}}};

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   CLOCK   ////////////////////

pll pll
(
	.refclk(CLK_50M),
	.rst(1'b0),
	.outclk_0(clk_sys),      // 40 MHz
	.locked(pll_locked)
);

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
wire rotate_ccw = ~mod[2];
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
