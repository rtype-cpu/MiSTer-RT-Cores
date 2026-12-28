//============================================================================
//  Arcade: Alpha Denshi Equites board for MiSTer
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
	"A.EQUITES;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0H2O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[10:8],Music Pitch (FRQ),Standard,+1,+2,+3,-4,-3,-2,-1;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"O[14],Test Mode at Reset,Off,On;",
	"h1-;",
	"h1O[15],Save Records,On OSD open,Off;",
	"h1T[24],Save Records Now;",
	"-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Button 3,Start 1P,Start 2P,Coin,Service,Pause;",
	"jn,A,B,X,Start,R,Select,Y,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 48 MHz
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
wire   [7:0] ioctl_dout, nv_q;
wire  [15:0] ioctl_index;
reg          nv_save = 0;

wire  [31:0] joystick_0, joystick_1;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({13'd0, sideways, battery, direct_video}),
	.forced_scandoubler(forced_scandoubler),
	.direct_video(direct_video),
	.video_rotated(video_rotated),
	.gamma_bus(gamma_bus),

	.ioctl_download(ioctl_download),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index),
	.ioctl_upload_req(nv_save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(nv_q),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 1, byte 0: bits 1-0 board: 0 Equites, 1 Bull Fighter and Koukou Yakyuu, 2 Gekisou
//                  bit 4 the monitor is not turned on its side
//          byte 1: position of the FRQ pot, 0-100
reg [7:0] mod = 0;
reg [7:0] pot = 25;
reg [7:0] sw  = 0;
always @(posedge clk_sys) if (ioctl_wr) begin
	if (ioctl_index[7:0] == 1   && ioctl_addr == 0) mod <= ioctl_dout;
	if (ioctl_index[7:0] == 1   && ioctl_addr == 1) pot <= ioctl_dout;
	if (ioctl_index[7:0] == 254 && ioctl_addr == 0) sw  <= ioctl_dout;
end
wire battery  = (mod[1:0] == 2);
wire sideways = mod[4];

// The switches (254) can change while the game runs, everything else is loaded in reset.
wire dl_rom = ioctl_download && ioctl_index[7:0] == 0;
wire dl_nv  = ioctl_download && ioctl_index[7:0] == 4;
reg  loaded = 0, dl_old = 0;
always @(posedge clk_sys) begin
	dl_old <= dl_rom;
	if (dl_old & ~dl_rom) loaded <= 1;
	if (dl_rom) loaded <= 0;
end
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | ~loaded | dl_rom | dl_nv | (ioctl_download && ioctl_index[7:0] == 1);

// Gekisou keeps its records in battery RAM. The HPS reads them back into the nvram file.
reg osd_old = 0, now_old = 0, dirty = 0;
wire nv_dirty;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	now_old <= status[24];
	nv_save <= 0;
	if (nv_dirty) dirty <= 1;
	if (battery && ((OSD_STATUS & ~osd_old & dirty & ~status[15]) | (status[24] & ~now_old))) begin
		nv_save <= 1;
		dirty   <= 0;
	end
	if (~loaded) dirty <= 0;
end

wire        ce_pix;
wire [11:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;

reg vblank_old;
always @(posedge clk_sys) vblank_old <= vblank;

wire [15:0] in0;
wire  [7:0] in1;
wire        paused;
controls controls
(
	.clk(clk_sys), .reset(reset), .frame(vblank & ~vblank_old), .kind(mod[1:0]),
	.joy1(joystick_0[11:0]), .joy2(joystick_1[11:0]), .dip(sw[5:0]), .test_mode(status[14]),
	.in0(in0), .in1(in1), .paused(paused)
);
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

reg [6:0] frq;
always @(posedge clk_sys) frq <= pot[6:0] + {{4{status[10]}}, status[10:8]};

equites_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .gekisou(battery),
	.rom_wr(ioctl_wr && dl_rom && !ioctl_addr[26:18]), .rom_a(ioctl_addr[17:0]), .rom_d(ioctl_dout),
	.in0(in0), .in1(in1), .frq(frq), .turn(status[7]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.nv_a(ioctl_addr[11:0]), .nv_d(ioctl_dout), .nv_we(ioctl_wr && dl_nv && !ioctl_addr[26:12]),
	.nv_q(nv_q), .nv_dirty(nv_dirty),
	.ce_pix(ce_pix), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .rgb(rgb),
	.audio(audio),
	.dbg_a(), .dbg_d(), .dbg_wr(), .dbg_undoc(), .dbg_sa(), .dbg_sd(), .dbg_swr(), .dbg_sio()
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video | sideways;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(256, 12) arcade_video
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
