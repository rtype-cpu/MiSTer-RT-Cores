//============================================================================
//  Arcade: Space Stranger 1 and 2 (Yachiyo, 1978) and
//          Rotary Fighter (Kasco, 1979) for MiSTer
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
	"A.ROTARYFIGHTER;;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"h1O[7],Color Overlay,On,Off;",
	"h3O[10],Overlay Strips,Photos,MAME;",
	"h2O[9],Red Flash (guess),On,Off;",
	"-;",
	"O[8],Flip Screen (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin,Service Coin,Pause;",
	"jn,A,Start,Select,R,X,L;",
	"V,v",`BUILD_DATE
};

//////////////////////////// clock

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),       // 40 MHz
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
	.status_menumask({12'd0, game[1], game == 1, game != 1, direct_video}),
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

reg [1:0] game = 0;                 // 0 Space Stranger, 1 Space Stranger 2, 2 Rotary Fighter
always @(posedge clk_sys) if(ioctl_wr && ioctl_index == 1 && ioctl_addr == 0) game <= ioctl_dout[1:0];

reg [7:0] dsw = 8'h19;
always @(posedge clk_sys) if(ioctl_wr && ioctl_index == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

wire rom_wr = ioctl_wr && ioctl_index == 0 && ioctl_addr[26:14] == 0;

reg [7:0] rst_cnt = '1;
wire      rst_req = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;
always @(posedge clk_sys) begin
	if(rst_req)              rst_cnt <= '1;
	else if(|rst_cnt)        rst_cnt <= rst_cnt - 1'd1;
end
wire reset = |rst_cnt;

//////////////////////////// controls

wire [31:0] joy = joy0 | joy1;

reg pause = 0;
always @(posedge clk_sys) begin
	reg old;
	old <= joy[9];
	if(~old & joy[9]) pause <= ~pause;
	if(reset) pause <= 0;
end

// Coin switches: a press gives one pulse of 0.1 s, however long it is held.
wire       paused;
wire       rot = game[1];
reg  [1:0] coin;
always @(posedge clk_sys) begin
	reg  [1:0] old;
	reg [21:0] cnt[2];
	for(int i = 0; i < 2; i++) begin
		old[i] <= joy[7+i];
		if(joy[7+i] & ~old[i] & ~coin[i]) begin coin[i] <= 1; cnt[i] <= '1; end
		else if(|cnt[i]) begin if(~paused) cnt[i] <= cnt[i] - 1'd1; end
		else coin[i] <= 0;
		if(reset) begin coin[i] <= 0; cnt[i] <= 0; end
	end
end

// With the cabinet switch on Upright both pads work for both players.
wire       cocktail = dsw[7];
wire [1:0] fire  = cocktail ? {joy1[4], joy0[4]} : {2{joy[4]}};
wire [1:0] left  = cocktail ? {joy1[1], joy0[1]} : {2{joy[1]}};
wire [1:0] right = cocktail ? {joy1[0], joy0[0]} : {2{joy[0]}};

// Switches as the .mra file has them, to the order of the boards.
// Rotary Fighter: 1:0 lives, 2 bonus life, 3 coinage, 4 reward, 6:5 reward score, 7 cabinet
wire [7:0] sw = rot ? {~dsw[0], dsw[6:5], dsw[4], dsw[3], dsw[2], ~dsw[7], ~dsw[1]} :
                      {dsw[7], 2'b00, dsw[4:0]};

//////////////////////////// board

wire        ce_pix, hbl, vbl, hs, vs;
wire [23:0] rgb;
wire [15:0] audio;

board board
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause),
	.paused(paused),

	.game(game),
	.coin(coin[0]),
	.service(coin[1] & ~rot),
	.test(dsw[5] & ~rot),
	.fast_shot(dsw[6] & game == 1),
	.start({joy[6], joy[5]}),
	.fire(fire), .left(left), .right(right),
	.dsw(sw),

	.flip(status[8]),
	.overlay(~status[7]),
	.foil_mame(status[10]),
	.red_flash(~status[9]),
	.h_adj(status[19:16]), .v_adj(status[23:20]), .short_mode(status[25:24]),

	.ce_pix(ce_pix),
	.hblank(hbl),
	.vblank(vbl),
	.hsync(hs),
	.vsync(vs),
	.rgb(rgb),

	.audio(audio),
	.coin_counter(),
	.award(),

	.dl_wr(rom_wr),
	.dl_addr(ioctl_addr[13:0]),
	.dl_data(ioctl_dout)
);

assign AUDIO_L  = audio;
assign AUDIO_R  = audio;
assign LED_USER = ioctl_download;

//////////////////////////// video

wire no_rotate = status[3] | direct_video;

wire [1:0] ar = status[2:1];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 12'd4 : 12'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 12'd3 : 12'd4) : 12'd0;

arcade_video #(.WIDTH(256), .DW(24)) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.ce_pix(ce_pix),
	.RGB_in(rgb),
	.HBlank(hbl),
	.VBlank(vbl),
	.HSync(hs),
	.VSync(vs),
	.fx(status[6:4])
);

screen_rotate screen_rotate
(
	.*,
	.rotate_ccw(~status[8]),      // the HDMI picture stays upright with Flip Screen on
	.no_rotate(no_rotate),
	.flip(1'b0)
);

endmodule
