//============================================================================
//  Commando (Sega, 1983)
//
//  Konami's board of 1981/82, known from Loco-Motion, whose schematic exists.
//  Processor board: Z80 at 3.072 MHz, which waits for the video memory.
//  Sound board: Z80 and two AY-3-8910 at 1.789 MHz.
//
//  ROM image: 0000 program (5000), 5000 sound program (1000), 6000 pictures
//  (2000), 8000 dots (100), 8100 tile colours (100), 8200 palette (20).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The processor waits while the video circuit has the memory, from the Loco-Motion schematic;
// MAME does not model this.
//
// The watchdog counts 15 pictures, from the Loco-Motion schematic; this differs from MAME,
// which waits about 3 seconds.
//
// The sound interrupt comes when SOUNDON goes away, from the Loco-Motion schematic (B3); this
// differs from MAME, which takes the other edge.
module commsega_board
#(parameter DOT = 8)                  // clocks for each dot, 2 in the simulation
(
	input             clk,            // DOT x 6.144 MHz
	input             reset,
	input             pause,
	input             as_mame,        // simulation: without the waits, objects as in MAME

	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1,          // A000
	input       [7:0] in_p2,          // A080
	input       [7:0] in_dsw1,        // A100
	input       [7:0] in_dsw2,        // A180
	input             turn,           // added: the whole picture by 180 degrees
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix = 0,
	output reg  [7:0] prom_q,         // BBGGGRRR
	output            tick,           // the program gets its interrupt
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg [2:0] div = 0;
always @(posedge clk) begin div <= (div == DOT - 1) ? 3'd0 : div + 1'd1; ce_pix <= (div == DOT - 1); end

wire [8:0] h, v;
wire       vbl, vbl_start;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .vbl_start(vbl_start), .vbl(vbl),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// A pause begins and ends at the interrupt, so the program finds the beam where it left it
reg  hold = 0;
always @(posedge clk) if (reset) hold <= 0; else if (vbl_start) hold <= pause;
assign tick = vbl_start & ~hold;

wire ce_p = ce_pix &  h[0] & ~hold;          // 3.072 MHz, rises when 1H falls
wire ce_n = ce_pix & ~h[0] & ~hold;

// 14.31818 MHz / 8, two steps for each clock
localparam [18:0] SMOD = 19'd180224, SADD = 19'd13125 * (8 / DOT);
reg [18:0] sacc = 0;
reg        sstep = 0, shalf = 0;
wire [18:0] snext = sacc + SADD;
always @(posedge clk) begin
	sstep <= 0;
	if (!hold) begin
		if (snext >= SMOD) begin sacc <= snext - SMOD; sstep <= 1; shalf <= ~shalf; end
		else sacc <= snext;
	end
end
wire ces_p = sstep &  shalf;
wire ces_n = sstep & ~shalf;

// ---------------------------------------------------------------- reset

// 74LS161 at 1A: 15 pictures without a write to A080 start the game again
reg  [3:0] dog = 0;
wire       dog_bite = &dog;
wire       rst_n = ~(reset | dog_bite);

// ---------------------------------------------------------------- main processor

wire [15:0] a;
wire  [7:0] dout;
wire        mreq_n, rd_n, wr_n, m1_n;
reg   [7:0] din;
reg         nmi = 0;
reg   [7:0] latch = 0;                        // 0 sound, 1 NMI, 2 mute, 3 flip, 4-6 counters, 7 stars

// The video circuit has the memory while 2H is high
wire wait_n = as_mame | ~(a[15] & ~mreq_n & ~rd_n & h[1]);

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(wait_n), .INT_n(1'b1), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

wire wr_now = ~mreq_n & ~wr_n;
reg  wr_old = 0;
always @(posedge clk) wr_old <= wr_now;
wire wr = wr_now & ~wr_old;

wire sel_code  = a[15:11] == 5'b1000_0;       // 8000-87ff
wire sel_attr  = a[15:11] == 5'b1000_1;       // 8800-8fff
wire sel_ram   = a[15:11] == 5'b1001_1;       // 9800-9fff
wire sel_io    = a[15:13] == 3'b101;          // a000-bfff
wire sel_shape = sel_io & (a[8:7] == 2'd0);
wire sel_dog   = sel_io & (a[8:7] == 2'd1);
wire sel_sound = sel_io & (a[8:7] == 2'd2);
wire sel_latch = sel_io & (a[8:7] == 2'd3);

wire [7:0] rom_q, ram_q, code_q, attr_q;
always @* begin
	din = 8'hFF;
	if (~a[15])        din = rom_q;
	else if (sel_code) din = code_q;
	else if (sel_attr) din = attr_q;
	else if (sel_ram)  din = ram_q;
	else if (sel_io) case (a[8:7])
		2'd0: din = in_p1;
		2'd1: din = in_p2;
		2'd2: din = in_dsw1;
		2'd3: din = in_dsw2;
	endcase
end

wire [7:0] rom_byte;
dpram #(15) main_rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr < 16'h5000), .a_dout(), .b_addr(a[14:0]), .b_dout(rom_byte));
assign rom_q = a[14:12] < 3'd5 ? rom_byte : 8'h00;

// The memories are cleared before the start, as MAME has them
reg  [11:0] clr = 0;
always @(posedge clk) clr <= clr + 1'd1;
wire [10:0] ram_a = reset ? clr[10:0] : a[10:0];
wire  [7:0] ram_d = reset ? 8'h00 : dout;

wire [10:0] vram_a;
wire  [7:0] vcode, vattr;
dpram #(11) ram     (.clk(clk), .a_addr(ram_a), .a_din(ram_d), .a_we(reset | (wr & sel_ram)),  .a_dout(ram_q),  .b_addr(11'd0),  .b_dout());
dpram #(11) coderam (.clk(clk), .a_addr(ram_a), .a_din(ram_d), .a_we(reset | (wr & sel_code)), .a_dout(code_q), .b_addr(vram_a), .b_dout(vcode));
dpram #(11) attrram (.clk(clk), .a_addr(ram_a), .a_din(ram_d), .a_we(reset | (wr & sel_attr)), .a_dout(attr_q), .b_addr(vram_a), .b_dout(vattr));

reg [3:0] shape[0:15];
always @(posedge clk) if (reset | (wr & sel_shape)) shape[ram_a[3:0]] <= ram_d[3:0];

reg [7:0] sound = 0;
always @(posedge clk) begin
	if (wr & sel_sound) sound <= dout;
	if (wr & sel_latch) latch[a[2:0]] <= dout[0];
	if (!latch[1]) nmi <= 0;
	else if (vbl_start & ~hold) nmi <= 1;
	if (vbl_start & ~hold) dog <= dog + 1'd1;
	if (wr & sel_dog) dog <= 0;
	if (!rst_n) begin sound <= 0; latch <= 0; nmi <= 0; end
	if (reset) dog <= 0;
end

// ---------------------------------------------------------------- sound processor

wire [15:0] sa;
wire  [7:0] sdo;
wire        s_mreq_n, s_rd_n, s_wr_n, s_iorq_n, s_m1_n;
reg   [7:0] sdi;
reg         s_int = 0, on_old = 0;

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(clk), .CEN_p(ces_p), .CEN_n(ces_n),
	.WAIT_n(1'b1), .INT_n(~s_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.A(sa), .DI(sdi), .DO(sdo)
);

wire swr_now = ~s_mreq_n & ~s_wr_n;
reg  swr_old = 0;
always @(posedge clk) swr_old <= swr_now;
wire swr = swr_now & ~swr_old;

// The interrupt comes when the program takes SOUNDON away, 7474 at B3 behind
// an inverter. MAME takes the other edge.
always @(posedge clk) begin
	on_old <= latch[0];
	if (as_mame ? (latch[0] & ~on_old) : (~latch[0] & on_old)) s_int <= 1;
	if (~s_iorq_n & ~s_m1_n) s_int <= 0;
	if (!rst_n) begin s_int <= 0; on_old <= 0; end
end

// Timer of the sound board, 5120 clocks: LS393, LS93 and LS90
reg  [8:0] tdiv = 0;
reg  [2:0] five = 0;
reg        ten = 0;
always @(posedge clk) begin
	if (ces_p) begin
		tdiv <= tdiv + 1'd1;
		if (&tdiv) begin
			five <= (five == 3'd4) ? 3'd0 : five + 1'd1;
			if (five == 3'd4) ten <= ~ten;
		end
	end
	if (reset) begin tdiv <= 0; five <= 0; ten <= 0; end
end
wire [7:0] timer = {ten, five[2:1], tdiv[8], 4'd0};

wire [7:0] srom_q, sram_q, ay1_q, ay2_q;
// The program sets no interrupt mode, so the processor takes RST 38 (FF) from the idle bus
always @* if (!s_iorq_n) sdi = 8'hFF;
else case (sa[14:12])
	3'd0:    sdi = srom_q;
	3'd2:    sdi = sram_q;
	3'd4:    sdi = ay1_q;
	3'd6:    sdi = ay2_q;
	default: sdi = 8'hFF;
endcase

dpram #(12) sound_rom (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:12] == 4'h5), .a_dout(), .b_addr(sa[11:0]), .b_dout(srom_q));
dpram #(10) sound_ram (.clk(clk), .a_addr(reset ? clr[9:0] : sa[9:0]), .a_din(reset ? 8'h00 : sdo), .a_we(reset | (swr & (sa[15:12] == 4'h2))), .a_dout(sram_q), .b_addr(10'd0), .b_dout());

// ---------------------------------------------------------------- sound chips

wire [3:0] lev[0:5];
ay8910 ay1
(
	.clk(clk), .ce(ces_p), .reset(~rst_n),
	.wr_addr(swr & (sa[15:12] == 4'h5)), .wr_data(swr & (sa[15:12] == 4'h4)), .din(sdo), .dout(ay1_q),
	.port_a(sound), .port_b(timer), .lev_a(lev[0]), .lev_b(lev[1]), .lev_c(lev[2])
);
ay8910 ay2
(
	.clk(clk), .ce(ces_p), .reset(~rst_n),
	.wr_addr(swr & (sa[15:12] == 4'h7)), .wr_data(swr & (sa[15:12] == 4'h6)), .din(sdo), .dout(ay2_q),
	.port_a(8'hFF), .port_b(8'hFF), .lev_a(lev[3]), .lev_b(lev[4]), .lev_c(lev[5])
);

// The board can put 0.22 and 0.047 uF on each voice by a write to 3000-3fff.
// This program never does.

// measured levels of an AY-3-8910 output with 1 kOhm, 8191 is the loudest
function [12:0] volt(input [3:0] l);
	case (l)
		 0: volt = 13'd0;    1: volt = 13'd111;  2: volt = 13'd145;  3: volt = 13'd189;
		 4: volt = 13'd257;  5: volt = 13'd357;  6: volt = 13'd479;  7: volt = 13'd780;
		 8: volt = 13'd962;  9: volt = 13'd1576; 10: volt = 13'd2181; 11: volt = 13'd2897;
		12: volt = 13'd3871; 13: volt = 13'd4904; 14: volt = 13'd6491; 15: volt = 13'd8191;
	endcase
endfunction

// one after the other, the sum of six
reg  [2:0] turn_n = 0;
reg [15:0] sum = 0;
reg [12:0] one = 0;
always @(posedge clk) begin
	turn_n <= turn_n + 1'd1;
	one    <= turn_n < 3'd6 ? volt(lev[turn_n]) : 13'd0;
	if (turn_n == 0) begin
		sum   <= 0;
		audio <= latch[2] ? 16'sd0 : sum[15] ? 16'sh7FFF : sum;
	end
	else sum <= sum + one;
end

// ---------------------------------------------------------------- picture

wire [12:0] gfx_a;
wire  [7:0] gfx_q;
wire  [3:0] shape_a;
wire  [4:0] color;
dpram #(13) gfx (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:13] == 3'd3), .a_dout(), .b_addr(gfx_a), .b_dout(gfx_q));

video video
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h(h), .v(v), .vbl(vbl), .flip(latch[3]), .turn180(turn),
	.vram_a(vram_a), .code_q(vcode), .attr_q(vattr), .shape_a(shape_a), .shape_q(shape[shape_a]),
	.gfx_a(gfx_a), .gfx_q(gfx_q),
	.prom_wr(rom_wr && rom_addr[15:9] == 7'h40), .prom_addr(rom_addr[8:0]), .prom_data(rom_data[3:0]),
	.color(color)
);

reg [7:0] palette[0:31];
always @(posedge clk) begin
	if (rom_wr && rom_addr[15:5] == 11'h410) palette[rom_addr[4:0]] <= rom_data;
	if (ce_pix) prom_q <= palette[color];
end

endmodule
