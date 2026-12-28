//============================================================================
//  Arcade: Merlin's Money Maze (Zilec-Zenitone, 1986) for MiSTer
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
	"A.MERLINMM;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Start,Coin 10p,Coin 20p,Coin 50p,Coin 100p,Service,Pause;",
	"jn,Start,Select,R,Y,X,L,;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 49.152 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_upload, ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, ioctl_din;
reg          save = 0;
wire  [15:0] ioctl_index;
wire         running;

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
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),
	.ioctl_wait(ioctl_upload & running & ~reset),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 saved battery RAM, 254 the switches: banks 3, 1 and 2, coin tubes
reg [7:0] sw3 = 8'hFF, sw1 = 8'h0F, sw2 = 8'hFF, tubes = 8'hF0;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) case (ioctl_addr)
	0: sw3   <= ioctl_dout;
	1: sw1   <= ioctl_dout;
	2: sw2   <= ioctl_dout;
	3: tubes <= ioctl_dout;
	default: ;
endcase

wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4);
reg  reset = 1;
always @(posedge clk_sys) reset <= RESET | status[0] | buttons[1] | ~pll_locked | loading;

wire [7:0] coin_open, pay;
wire [3:0] coin, stick;
wire       start, service, pause_btn, tick;
controls controls
(
	.clk(clk_sys), .reset(reset), .tick(tick), .joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]), .coin_open(coin_open[3:0]),
	.coin(coin), .stick(stick), .start(start), .service(service), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13]) | ioctl_upload) & ~reset;

// What the game stored in the battery RAM is saved when the menu opens. A pause begins
// between two pictures: until then MiSTer has to wait, so that the file is one moment of the machine.
reg  osd_old = 0, changed = 0;
wire nv_changed;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	save    <= OSD_STATUS & ~osd_old & changed;
	if (ioctl_upload & ~running) changed <= 0;
	else if (nv_changed & ~reset) changed <= 1;
end

wire        ce_pix;
wire  [7:0] prom;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;

merlin_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:16]), .rom_addr(ioctl_addr[15:0]), .rom_data(ioctl_dout),
	.nv_addr(ioctl_addr[10:0]), .nv_din(ioctl_dout), .nv_we(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:11]),
	.nv_q(ioctl_din), .nv_changed(nv_changed), .running(running),
	.in0({2'b11, ~service & sw3[5], sw3[4:0]}),
	.in1(~{stick[1], stick[0], stick[3], start, stick[2], 3'b000}),
	.in2(sw1), .in3(sw2), .in4({~coin, tubes[3:0]}),
	.coin_open(coin_open), .pay(pay),
	.turn(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .prom_q(prom), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .picture_end(), .tick(tick),
	.audio(audio)
);

// Resistors at the colour PROM: 1k, 470, 220 ohm for red and green, 470 and 220 ohm for blue
function [7:0] level(input [2:0] b);
	level = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
wire [23:0] rgb = {level(prom[2:0]), level(prom[5:3]), level({prom[7:6], 1'b0})};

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
