//============================================================================
//  Arcade: Chicken Farm for MiSTer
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
	"A.CFARM;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[15],Picture Rate,60.0 Hz (15.8 kHz),61.2 Hz (16.1 kHz);",
	"O[14],Flip Screen (added),Off,On;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"O[24],Ticket Dispenser,Full,Empty;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Eat (Red),Trash (Blue),Farm (Yellow),Coin,Pause,Service,Test,Ticket Notch;",
	"jn,A,B,X,Select,L,R,Y;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 45.1584 MHz, 4 x the dot clock
wire clk_mem;      // 90.3168 MHz
wire clk_chip;     // the same, late, for the SDRAM chip
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.outclk_1(clk_mem),
	.outclk_2(clk_chip),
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
wire         ioctl_wait;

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
	.ioctl_wait(ioctl_wait),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches
reg [15:0] dsw = 16'h9B30;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) begin
	if (ioctl_addr[26:0] == 0) dsw[7:0]  <= ioctl_dout;
	if (ioctl_addr[26:0] == 1) dsw[15:8] <= ioctl_dout;
end

wire ram_ready;
reg        reset = 1;
reg  [6:0] reset_n = 0;              // at least 128 clocks, so nothing is on its way in the SDRAM afterwards
always @(posedge clk_sys) begin
	if (RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0) | ~ram_ready) reset_n <= 0;
	else if (reset_n != 7'd127) reset_n <= reset_n + 1'd1;
	reset <= (reset_n != 7'd127);
end

wire [15:0] in0, in1;
wire        notch, pause_btn, stopped;
controls controls
(
	.clk(clk_sys), .reset(reset), .stopped(stopped), .joy(joystick_0 | joystick_1), .dsw(dsw),
	.in0(in0), .in1(in1), .notch(notch), .pause(pause_btn)
);

reg paused = 0, pause_old = 0, pause = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	pause <= (paused | (OSD_STATUS & ~status[13])) & ~reset;
	if (reset) paused <= 0;
end

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

wire        cpu_rd, cpu_wr, cpu_ok;
wire [22:0] cpu_addr;
wire [15:0] cpu_d, cpu_q;
wire        gfx_rd, gfx_take, gfx_done, gfx_we;
wire [18:0] gfx_addr;
wire  [4:0] gfx_wa;
wire [15:0] gfx_wd;
wire        snd_rd, snd_ok;
wire [23:0] snd_addr;
wire  [7:0] snd_q;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .stopped(stopped), .long_line(~status[15]), .flip(status[14]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.in0(in0), .in1(in1), .no_tickets(status[24]), .notch(notch), .control(),
	.cpu_rd(cpu_rd), .cpu_wr(cpu_wr), .cpu_addr(cpu_addr), .cpu_d(cpu_d), .cpu_q(cpu_q), .cpu_ok(cpu_ok),
	.gfx_rd(gfx_rd), .gfx_addr(gfx_addr), .gfx_take(gfx_take), .gfx_done(gfx_done),
	.clk_mem(clk_mem), .gfx_we(gfx_we), .gfx_wa(gfx_wa), .gfx_wd(gfx_wd),
	.snd_rd(snd_rd), .snd_addr(snd_addr), .snd_q(snd_q), .snd_ok(snd_ok),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

// Loading: two bytes make a word, the first one is the low half
reg         ld_wr = 0;
reg  [22:0] ld_addr;
reg  [15:0] ld_d;
wire        ld_ok;
wire        rom_wr = ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && ioctl_addr[26:0] < 27'h900000;
always @(posedge clk_sys) begin
	if (ld_ok) ld_wr <= 0;
	if (rom_wr) begin
		if (~ioctl_addr[0]) ld_d[7:0] <= ioctl_dout;
		else begin ld_d[15:8] <= ioctl_dout; ld_addr <= ioctl_addr[23:1]; ld_wr <= 1; end
	end
	if (~pll_locked) ld_wr <= 0;
end
assign ioctl_wait = ld_wr | ~ram_ready;

sdram sdram
(
	.clk(clk_sys), .clk_mem(clk_mem), .init(~pll_locked), .ready(ram_ready),
	.cpu_rd(cpu_rd), .cpu_wr(cpu_wr), .cpu_addr(cpu_addr), .cpu_d(cpu_d), .cpu_q(cpu_q), .cpu_ok(cpu_ok),
	.snd_rd(snd_rd), .snd_addr(snd_addr), .snd_q(snd_q), .snd_ok(snd_ok),
	.gfx_rd(gfx_rd), .gfx_addr(gfx_addr), .gfx_take(gfx_take), .gfx_done(gfx_done), .gfx_we(gfx_we), .gfx_wa(gfx_wa), .gfx_wd(gfx_wd), .gfx_reset(reset),
	.ld_wr(ld_wr), .ld_addr(ld_addr), .ld_d(ld_d), .ld_ok(ld_ok),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

// clock for the chip
altddio_out #(.intended_device_family("Cyclone V"), .lpm_type("altddio_out"), .width(1)) sdram_clk
(
	.datain_h(1'b1), .datain_l(1'b0), .outclock(clk_chip), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0), .oe_out()
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(512, 24) arcade_video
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
