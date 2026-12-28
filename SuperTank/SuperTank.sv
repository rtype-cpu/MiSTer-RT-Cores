//============================================================================
//  Arcade: Super Tank (Video Games GmbH, 1981) for MiSTer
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

assign VGA_F1 = 0;
assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;
assign FB_FORCE_BLANK = 0;

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign LED_USER  = ioctl_download;
assign BUTTONS   = 0;

wire [1:0] ar = status[122:121];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 13'd4 : 13'd3) : 13'(ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 13'd3 : 13'd4) : 13'd0;

`include "build_id.v"
localparam CONF_STR = {
	"SUPERTNK;;",
	"-;",
	"H0O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[2],Orientation,Vert,Horz;",
	"O[5:3],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"-;",
	"O[7:6],Picture rate,55 Hz,50 Hz (original),60 Hz;",
	"O[8],Game speed,Original,Follows picture;",
	"O[9],Flip Screen (added),Off,On;",
	"O[13:10],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"O[17:14],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin,Coin 2,Pause,Tilt;",
	"jn,A,Start,Select,R,L;",
	"V,v",`BUILD_DATE
};

wire         clk_sys;
wire         forced_scandoubler, direct_video;
wire   [1:0] buttons;
wire [127:0] status;
wire  [21:0] gamma_bus;
wire  [31:0] joystick_0, joystick_1;
wire         ioctl_download, ioctl_wr;
wire  [15:0] ioctl_index;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.EXT_BUS(),
	.gamma_bus(gamma_bus),

	.forced_scandoubler(forced_scandoubler),
	.direct_video(direct_video),

	.buttons(buttons),
	.status(status),
	.status_menumask({15'd0, direct_video}),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),

	.ioctl_download(ioctl_download),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index)
);

///////////////////////   CLOCKS   ///////////////////////////////

wire pll_locked;
pll pll (.refclk(CLK_50M), .rst(1'b0), .outclk_0(clk_sys), .locked(pll_locked));

///////////////////////   INPUTS   ///////////////////////////////

reg [7:0] dsw = 8'h03;
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

wire [31:0] j0 = joystick_0, j1 = joystick_1;

wire [1:0] coin_n;
coin_pulse coin1 (.clk(clk_sys), .in(j0[7]),                 .out_n(coin_n[0]));
coin_pulse coin2 (.clk(clk_sys), .in(j0[8] | j1[7] | j1[8]), .out_n(coin_n[1]));

wire [7:0] joys = ~{j1[0], j1[1], j1[2], j1[3], j0[0], j0[1], j0[2], j0[3]};
wire [7:0] inputs = {~j1[4], ~j0[4], 2'b11, ~(j0[6] | j1[5] | j1[6]), ~j0[5], coin_n[0], coin_n[1]};

reg pause = 0, old_pause;
always @(posedge clk_sys) begin
	old_pause <= j0[9] | j1[9];
	if (~old_pause & (j0[9] | j1[9])) pause <= ~pause;
	if (reset) pause <= 0;
end

wire tilt  = j0[10] | j1[10];
wire rom_dl = ioctl_download && (ioctl_index == 0);

reg  [7:0] rst_cnt = 8'hFF;
wire reset = (rst_cnt != 0);
always @(posedge clk_sys)
	if (RESET | status[0] | buttons[1] | rom_dl | tilt | ~pll_locked) rst_cnt <= 8'hFF;
	else if (rst_cnt != 0) rst_cnt <= rst_cnt - 1'd1;

///////////////////////   GAME   ///////////////////////////////

wire        ce_pix, hs, vs, hbl, vbl;
wire  [2:0] rgb;
wire [15:0] snd;

supertank supertank
(
	.clk(clk_sys), .reset(reset), .pause_req(pause),
	.joys(joys), .inputs(inputs), .dsw(dsw),
	.vmode(status[7:6]), .irq_vbl(status[8]), .flip(status[9]),
	.hpos(status[13:10]), .vpos(status[17:14]),
	.ce_pix(ce_pix), .rgb(rgb), .hsync(hs), .vsync(vs), .hblank(hbl), .vblank(vbl),
	.snd(snd),
	.dl_wr(ioctl_wr & rom_dl), .dl_addr(ioctl_addr[15:0]), .dl_data(ioctl_dout)
);

assign AUDIO_L   = pause ? 16'd0 : snd;
assign AUDIO_R   = AUDIO_L;
assign AUDIO_S   = 1;
assign AUDIO_MIX = 0;

///////////////////////   VIDEO   ///////////////////////////////

wire no_rotate  = status[2] | direct_video;
wire rotate_ccw = 0;
wire flip       = 0;
wire video_rotated;

screen_rotate screen_rotate (.*);

arcade_video #(.WIDTH(256), .DW(6)) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in({{2{rgb[2]}}, {2{rgb[1]}}, {2{rgb[0]}}}),
	.HBlank(hbl), .VBlank(vbl), .HSync(hs), .VSync(vs),
	.fx(status[5:3])
);

endmodule
