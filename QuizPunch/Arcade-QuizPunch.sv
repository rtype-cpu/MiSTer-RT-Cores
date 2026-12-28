//============================================================================
//  Arcade: Quiz Punch (Space Computer, 1988) for MiSTer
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
	"A.QUIZPUN;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Answer 1,Answer 2,Answer 3,Answer 4,Start 1P,Coin,Start 2P,Pause;",
	"jn,A,B,X,Y,Start,Select,R,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 48 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_upload, ioctl_wr, ioctl_wait;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, ioctl_din;
wire  [15:0] ioctl_index;
reg          save = 0;

wire  [31:0] joystick_0, joystick_1;
wire  [10:0] ps2_key;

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
	.ioctl_wait(ioctl_wait),
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.ps2_key(ps2_key)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 the EEPROM with the best scores, 254 the eight switches
reg [7:0] dsw = 8'hFF;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

reg second = 0;                                            // Quiz Punch 2, told by the .mra
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 1 && ioctl_addr == 0) second <= ioctl_dout[0];

// The switches arrive a moment after the ROM: the board starts 90 ms after the last file, with the right ones
wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4);
reg [22:0] after = 0;
always @(posedge clk_sys) after <= loading ? 23'd0 : after + {22'd0, ~after[22]};
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | loading | ~after[22];

wire [7:0] in_p, in_sys;
wire       pause_btn;
controls controls (.clk(clk_sys), .joy1(joystick_0), .joy2(joystick_1), .ps2_key(ps2_key), .in_p(in_p), .in_sys(in_sys), .pause(pause_btn));

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end

// What the game stored in its EEPROM is saved when the menu opens. The board stands still before the first byte is read and
// until the last one is, so the file and the program never use the memory together.
reg  [1:0] st = 0;
reg [25:0] wait_up = 0;
reg        osd_old = 0, changed = 0;
wire       nv_changed, stopped;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	save    <= 0;
	wait_up <= wait_up + 1'd1;
	case (st)
		0: if (OSD_STATUS & ~osd_old & changed) st <= 1;
		1: if (stopped) begin save <= 1; changed <= 0; wait_up <= 0; st <= 2; end
		2: if (ioctl_upload) st <= 3; else if (&wait_up) st <= 0;      // 1.4 s without an answer: nobody saves
		3: if (!ioctl_upload) st <= 0;
	endcase
	if (nv_changed & ~reset) changed <= 1;
	if (reset) st <= 0;
	if (loading) changed <= 0;
end
wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;

// Every press of the coin button counts, also a short one and one during a pause
wire coin, looked;
coins coins (.clk(clk_sys), .reset(reset), .looked(looked), .button(~in_sys[1]), .coin(coin));

wire pause = (paused | (OSD_STATUS & ~status[13]) | ioctl_upload | (st != 0)) & ~reset;

wire signed [15:0] audio;

quizpun_board board
(
	.clk(clk_sys), .reset(reset), .locked(pll_locked), .pause_in(pause), .pause(stopped), .looked(looked),
	.second(second),
	.rom_load(ioctl_download && ioctl_index[7:0] == 0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:20]), .rom_addr(ioctl_addr[19:0]), .rom_data(ioctl_dout), .rom_wait(ioctl_wait),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:7]), .nv_addr(ioctl_addr[6:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din), .nv_changed(nv_changed),
	.in_dsw(dsw), .in_p(in_p), .in_sys({in_sys[7:2], ~coin, in_sys[0]}),
	.turn(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(status[25:24]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH), .SDRAM_nCS(SDRAM_nCS),
	.SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

// inverted clock for the memory chip
altddio_out #(
	.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)
) sdramclk (
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_sys), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(384, 24) arcade_video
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

// The picture lies on its side in the memory; ROT270 in MAME
wire no_rotate  = horizontal;
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
