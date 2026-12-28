//============================================================================
//  Arcade: Indy 800 (Kee Games / Atari, 1975) for MiSTer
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
	"A.INDY800;;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[11:8],CRT H Position,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"O[15:12],CRT V Position,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[19:16],Player 1 drives,Near Side (3 or 7),1 Blue,2 Red,3 White,4 Light Blue,5 Green,6 Yellow,7 Peach,8 Purple;",
	"O[21:20],Play Time,120 s,96 s,71 s,170 s;",
	"O[22],Games start by,Coins,Panel (Start);",
	"O[23],Panel: Cars let in,Paid,All Eight;",
	"O[25:24],Volume Switch,Full,1/2,1/4,1/8;",
	"O[27:26],Test Jumper,Off,Dots,White,Black;",
	"-;",
	"O[29:28],Pad Steering,Full,3/4,1/2,1/4;",
	"O[30],Analog Stick,On,Off;",
	"O[32:31],Spinner Speed,100%,200%,50%,25%;",
	"O[33],Spinner Direction,Normal,Reversed;",
	"O[34],Pause in Menu,Off,On;",
	"-;",
	"R[0],Reset;",
	"J1,Gas,Brake,Horn,Coin,Start (Panel),Pause;",
	"jn,A,B,X,Select,Start,L;",
	"V,v",`BUILD_DATE
};

//////////////////////////// clock

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),       // 57.272727 MHz, four times the crystal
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
wire  [10:0] ps2_key;

wire  [31:0] joy[0:5];
wire  [15:0] stick[0:5];
wire   [8:0] spin[0:5];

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

	.ps2_key(ps2_key),
	.joystick_0(joy[0]), .joystick_1(joy[1]), .joystick_2(joy[2]), .joystick_3(joy[3]), .joystick_4(joy[4]), .joystick_5(joy[5]),
	.joystick_l_analog_0(stick[0]), .joystick_l_analog_1(stick[1]), .joystick_l_analog_2(stick[2]),
	.joystick_l_analog_3(stick[3]), .joystick_l_analog_4(stick[4]), .joystick_l_analog_5(stick[5]),
	.spinner_0(spin[0]), .spinner_1(spin[1]), .spinner_2(spin[2]), .spinner_3(spin[3]), .spinner_4(spin[4]), .spinner_5(spin[5])
);

wire rom_wr  = ioctl_wr && ioctl_index[7:0] == 0 && ioctl_addr[26:10] == 0;
wire loading = ioctl_download && ioctl_index[7:0] == 0;
reg [19:0] after = 0;
reg        reset = 1;
always @(posedge clk_sys) begin
	after <= loading | ~pll_locked ? 20'd0 : after + {19'd0, ~after[19]};
	reset <= RESET | status[0] | buttons[1] | ~after[19];
end

//////////////////////////// controls: six pads, and the keyboard for the players 7 and 8

// right, left, -, -, gas, brake, horn, coin, start, pause
reg [9:0] key7 = 0, key8 = 0;
always @(posedge clk_sys) begin
	reg old;
	old <= ps2_key[10];
	if (old != ps2_key[10]) case (ps2_key[8:0])
		9'h174: key7[0] <= ps2_key[9];    // arrows
		9'h16B: key7[1] <= ps2_key[9];
		9'h175: key7[4] <= ps2_key[9];
		9'h172: key7[5] <= ps2_key[9];
		9'h114: key7[6] <= ps2_key[9];    // right Ctrl
		9'h03D: key7[7] <= ps2_key[9];    // 7
		9'h023: key8[0] <= ps2_key[9];    // D A W S
		9'h01C: key8[1] <= ps2_key[9];
		9'h01D: key8[4] <= ps2_key[9];
		9'h01B: key8[5] <= ps2_key[9];
		9'h015: key8[6] <= ps2_key[9];    // Q
		9'h03E: key8[7] <= ps2_key[9];    // 8
		default: ;
	endcase
end

wire [9:0] ply[0:7];
wire [7:0] stk[0:7];
wire [8:0] spn[0:7];
genvar g;
generate for (g = 0; g < 6; g = g + 1) begin : pads
	assign ply[g] = joy[g][9:0];
	assign stk[g] = stick[g][7:0];
	assign spn[g] = spin[g];
end endgenerate
assign ply[6] = key7;
assign ply[7] = key8;
assign stk[6] = 0;
assign stk[7] = 0;
assign spn[6] = 0;
assign spn[7] = 0;

wire flip = status[7];

// The seats go around the table: the next player gets the next car. The first car is the one whose score stands upright at the
// lower end of the monitor
wire [3:0] sel   = status[19:16];
wire [2:0] first = sel == 0 || sel > 8 ? (flip ? 3'd6 : 3'd2) : 3'(sel - 1'd1);

wire       hold, hs, vs, hbl, vbl, ce_pix;
wire [7:0] wa, wb;
reg  [7:0] gas, brake, horn, coin;
generate for (g = 0; g < 8; g = g + 1) begin : seats
	reg [2:0] who;
	reg [9:0] j;
	reg [7:0] st;
	reg [8:0] sp;
	always @(posedge clk_sys) begin
		who <= 3'(g) - first;
		j   <= ply[who];
		st  <= stk[who];
		sp  <= spn[who];
		gas[g] <= j[4]; brake[g] <= j[5]; horn[g] <= j[6]; coin[g] <= j[7];
	end
	controls controls
	(
		.clk(clk_sys), .reset(reset), .stop(hold), .frame(vs),
		.right(j[0]), .left(j[1]), .stick(st), .spinner(sp),
		.pad_speed(status[29:28]), .stick_on(~status[30]), .spin_speed(status[32:31]), .spin_rev(status[33]),
		.wa(wa[g]), .wb(wb[g])
	);
end endgenerate

wire start_btn = joy[0][8] | joy[1][8] | joy[2][8] | joy[3][8] | joy[4][8] | joy[5][8];
wire pause_key = joy[0][9] | joy[1][9] | joy[2][9] | joy[3][9] | joy[4][9] | joy[5][9];
reg  pause_btn = 0, osd = 0;
always @(posedge clk_sys) begin
	reg old;
	old <= pause_key;
	osd <= OSD_STATUS;
	if (~old & pause_key) pause_btn <= ~pause_btn;
	if (reset) pause_btn <= 0;
end

//////////////////////////// board

wire [23:0] rgb;
wire [39:0] speed;
wire  [7:0] skid, crash, tone, quiet;
wire signed [15:0] audio;

indy800 board
(
	.clk(clk_sys), .reset(reset),
	.pause(pause_btn | (status[34] & osd)), .hold(hold),

	.coin(coin), .wa(wa), .wb(wb), .gas(gas), .brake(brake), .horn(horn),
	.panel(status[22]), .start(start_btn & status[22]), .free({8{status[22] & status[23]}}),
	.playtime(status[21:20]), .test(status[27:26]),

	.flip(flip), .hpos(status[11:8]), .vpos(status[15:12]),
	.ce_pix(ce_pix), .hblank(hbl), .vblank(vbl), .hsync(hs), .vsync(vs), .rgb(rgb),

	.speed(speed), .skid(skid), .crash(crash), .tone(tone), .quiet(quiet),

	.dl_wr(rom_wr), .dl_addr(ioctl_addr[9:0]), .dl_data(ioctl_dout)
);

sound sound
(
	.clk(clk_sys), .reset(reset), .stop(hold),
	.speed(speed), .skid(skid), .crash(crash), .tone(tone), .quiet(quiet),
	.volume(status[25:24]), .out(audio)
);

assign AUDIO_L  = audio;
assign AUDIO_R  = audio;
assign LED_USER = ioctl_download;

//////////////////////////// video

wire no_rotate = status[3] | direct_video;

wire [1:0] ar = status[2:1];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 12'd4 : 12'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 12'd3 : 12'd4) : 12'd0;

arcade_video #(.WIDTH(652), .DW(24)) arcade_video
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
	.rotate_ccw(flip) ,           // the HDMI picture stays upright with Flip Screen on
	.no_rotate(no_rotate),
	.flip(1'b0)
);

endmodule
