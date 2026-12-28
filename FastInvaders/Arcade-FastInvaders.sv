//============================================================================
//  Arcade: Fast Invaders (Fiberglass, 1979) for MiSTer
//
//  Copyright (C) 2026 rtype-cpu
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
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

assign VGA_F1        = 0;
assign VGA_SCALER    = 0;
assign VGA_DISABLE   = 0;
assign HDMI_FREEZE   = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;
`ifdef MISTER_FB
assign FB_FORCE_BLANK = 0;
`endif

assign AUDIO_S   = 1;
assign AUDIO_MIX = 0;

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;

//////////////////////////// menu

`include "build_id.v"
localparam CONF_STR = {
	"A.FASTINV;;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[11:8],CRT H Position,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"O[24:20],CRT V Position,0,+1,+2,+3,+4,+5,+6,+7,+8,-23,-22,-21,-20,-19,-18,-17,-16,-15,-14,-13,-12,-11,-10,-9,-8,-7,-6,-5,-4,-3,-2,-1;",
	"O[19],Narrow Picture,Off,On;",
	"-;",
	"O[15],Game Speed,Original,Smooth (faster);",
	"O[16],Picture Rate,55 Hz,Original 50 Hz;",
	"O[18:17],Shot Speed (guess),Normal,Slow,Fast,Very Fast;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin,Tilt,Pause;",
	"jn,A,Start,X,Select,,L;",
	"V,v",`BUILD_DATE
};

//////////////////////////// clock

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),       // 48 MHz
	.locked(pll_locked)
);

//////////////////////////// HPS

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler, direct_video, video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr;
wire  [15:0] ioctl_index;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;

wire  [31:0] joy0, joy1;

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
	.ioctl_index(ioctl_index),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),

	.joystick_0(joy0),
	.joystick_1(joy1)
);

reg [7:0] sw = 8'h3C;
reg       v8275 = 0;
always @(posedge clk_sys) if(ioctl_wr) begin
	if(ioctl_index == 254 && ioctl_addr == 0) sw <= ioctl_dout;
	if(ioctl_index == 1   && ioctl_addr == 0) v8275 <= ioctl_dout[0];     // which of the two board versions
end

wire rom_wr = ioctl_wr && ioctl_index == 0 && ioctl_addr[26:16] == 0;

reg [7:0] rst_cnt = '1;
wire      rst_req = RESET | status[0] | buttons[1] | (ioctl_download && ioctl_index == 0) | ~pll_locked;
always @(posedge clk_sys) begin
	if(rst_req)              rst_cnt <= '1;
	else if(|rst_cnt)        rst_cnt <= rst_cnt - 1'd1;
end
wire reset = |rst_cnt;

//////////////////////////// controls

wire [31:0] joy = joy0 | joy1;    // the board has one set of controls for both players

reg pause = 0;
always @(posedge clk_sys) begin
	reg old;
	old <= joy[9];
	if(~old & joy[9]) pause <= ~pause;
	if(reset) pause <= 0;
end

//////////////////////////// board

wire               ce_pix, hbl, vbl, hs, vs, pix;
wire signed [15:0] audio;
wire               flip = status[7];

fastinv board
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause),
	.v8275(v8275),

	.right(joy[0]),
	.left(joy[1]),
	.fire(joy[4]),
	.start1(joy[5]),
	.start2(joy[6]),
	.coin(joy[7]),
	.tilt(joy[8]),
	.dip(sw),

	.flip(flip),
	.hpos(status[11:8]),
	.vpos(status[24:20]),
	.narrow(status[19]),
	.smooth(status[15]),
	.rate50(status[16]),
	.shot_speed(status[18:17]),

	.ce_pix(ce_pix),
	.hblank(hbl),
	.vblank(vbl),
	.hsync(hs),
	.vsync(vs),
	.pix(pix),

	.audio(audio),

	.dl_wr(rom_wr),
	.dl_addr(ioctl_addr[15:0]),
	.dl_data(ioctl_dout)
);

assign AUDIO_L  = audio;
assign AUDIO_R  = AUDIO_L;
assign LED_USER = ioctl_download;

//////////////////////////// video

wire no_rotate = status[3] | direct_video;

wire [1:0] ar = status[2:1];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 12'd4 : 12'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 12'd3 : 12'd4) : 12'd0;

arcade_video #(.WIDTH(640), .DW(24)) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.ce_pix(ce_pix),
	.RGB_in({24{pix}}),
	.HBlank(hbl),
	.VBlank(vbl),
	.HSync(hs),
	.VSync(vs),
	.fx(status[6:4])
);

screen_rotate screen_rotate
(
	.*,
	.rotate_ccw(~flip),           // the HDMI picture stays upright with Flip Screen on
	.no_rotate(no_rotate),
	.flip(1'b0)
);

endmodule
