//============================================================================
//  Nichibutsu mahjong boards of 1988-1989 with an upright picture:
//  Mahjong Satsujin Jiken and Telephone Mahjong
//
//  Z80 at 5 MHz, YM3812 at 2.5 MHz, 8 bit DAC, blitter with a frame buffer of
//  512 x 256 dots, gate array NB1413M3 for the inputs, the NMI and the sample
//  ROM.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,
	output            paused,       // the game stands still
	input             telephone,    // the game is Telephone Mahjong
	input             as_mame,      // for tests: the timing of MAME
	input             leap,         // for tests: this clock counts for four
	input             fast_blit,

	// 00000-0ffff program, 10000-2ffff samples, 30000-12ffff pictures,
	// 130000-14ffff more pictures or the protection ROM
	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input       [7:0] dsw,
	input      [29:0] panel1,       // KEY0-KEY4 as the program sees them, active low
	input      [29:0] panel2,       // KEY5-KEY9
	input       [5:0] stick,        // up, down, left, right, button 1, 2, active low
	input             stick_start,  // active low
	input       [7:2] in_sys,       // service, coin, credit clear, test, analyzer, memory reset, active low
	input             osd_flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,      // 0 the picture of the board, 1 6 % and 2 12 % shorter
	input             narrow,       // lines 3 % closer together

	output            ce_pix,
	output     [11:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio,

	input       [3:0] mark,         // tile to mark in the picture, 15 none

	// SDRAM
	output            mem_rd,
	output            mem_urgent,
	output     [20:0] mem_rd_addr,
	input      [15:0] mem_q,
	input             mem_rd_ok,
	output            mem_wr,
	output     [21:0] mem_wr_addr,
	output      [7:0] mem_wr_data,
	input             mem_wr_ok
);

////////////////////   CLOCK ENABLES   ////////////////////

wire [9:0] h;
wire [8:0] v;
reg [4:0] div = 0;
always @(posedge clk) div <= div + (leap ? 5'd4 : 5'd1);
wire ce_dot = div[1:0] == 0;        // dots of the board
// The game stops and goes on at the start of line 0, so it misses no interrupt and its place against the picture stays
// the same. Not in the clock of a port write.
reg  hold = 0;
always @(posedge clk) if (reset) hold <= 0; else if (div[1:0] == 2 && h == 0 && v == 0) hold <= pause;
assign paused = hold;
wire run   = ~hold | reset;
wire prot_late;                    // a word of the protection ROM is late: the processor waits
wire cen_p = run & div[2:0] == 0 & ~prot_late;
wire cen_n = run & div[2:0] == 4;
wire cen_fm = run & div[3:0] == 4;

////////////////////   LOADING   ////////////////////

// The first 192K go to memory in the FPGA, the rest to the SDRAM
wire       to_prg = rom_addr[20:16] == 0;
wire       to_voi = rom_addr[20:16] == 1 || rom_addr[20:16] == 2;
reg        wr_busy = 0;
reg [20:0] wr_a;
reg  [7:0] wr_d;
always @(posedge clk) begin
	if (mem_wr_ok) wr_busy <= 0;
	if (rom_wr & ~to_prg & ~to_voi) begin wr_busy <= 1; wr_a <= rom_addr - 21'h30000; wr_d <= rom_data; end
end
assign mem_wr = wr_busy;
assign mem_wr_addr = {1'b0, wr_a};
assign mem_wr_data = wr_d;
assign rom_wait = wr_busy;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;
reg   [7:0] din;
reg   [4:0] nmi = 0;

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(cen_p), .CEN_n(cen_n), .WAIT_n(1'b1), .INT_n(~irq), .NMI_n(nmi == 0), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .A(a), .DI(din), .DO(dout)
);

wire mem_we = ~mreq_n & ~wr_n;
wire io_wr  = ~iorq_n & ~wr_n;
wire io_rd  = ~iorq_n & ~rd_n & m1_n;
wire iack   = ~iorq_n & ~m1_n;
reg  io_wr_old = 0;
always @(posedge clk) io_wr_old <= io_wr;
wire out = io_wr & ~io_wr_old;      // one clock
wire [7:0] port = a[7:0];

// f000-f3ff lookup tables, f400-f7ff palette, f800-ffff RAM
wire at_top  = a[15:12] == 4'hf;
wire at_clut = at_top & a[11:10] == 2'b00;
wire at_pal  = at_top & a[11:10] == 2'b01;
wire at_ram  = at_top & a[11];

wire [7:0] main_q, ram_q, voice_q, clut_cpu_q, pal_lo_cpu, pal_hi_cpu;
dpram #(16) main_rom (.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & to_prg), .a_dout(),
	.b_addr(a), .b_dout(main_q));
wire ram_we = mem_we & at_ram;
dpram #(11) ram (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(ram_we), .a_dout(ram_q), .b_addr(11'd0), .b_dout());

// The samples are read with IN: the low half of the address is the high half of the port address
reg  [7:0] ctrl = 0;                // port b0: 1 coin counter, 5 NMI on, 6-7 sample bank
wire [16:0] voice_a = {ctrl[7:6], a[6:0], a[15:8]};
dpram #(17) voice_rom (.clk(clk), .a_addr({rom_addr[17], rom_addr[15:0]}), .a_din(rom_data), .a_we(rom_wr & to_voi), .a_dout(),
	.b_addr(voice_a), .b_dout(voice_q));

////////////////////   PORTS   ////////////////////

reg  [7:0] in_sel = 8'hff, dac = 0, scroll = 0, layer = 0;
reg  [3:0] romsel = 0;
reg  [6:0] table_no = 0;

always @(posedge clk) begin
	if (out) case (port[7:4])
		4'h4: table_no <= dout[6:0];
		4'h6: romsel <= dout[3:0];
		4'h7: scroll <= dout;
		4'ha: in_sel <= dout;
		4'hb: ctrl <= dout;
		4'hd: dac <= dout;
		4'he: layer <= dout;
		default: ;
	endcase
	if (reset) begin in_sel <= 8'hff; ctrl <= 0; dac <= 0; romsel <= 0; scroll <= 0; table_no <= 0; layer <= 0; end
end

// Telephone Mahjong: with bit 5 of port e0 the protection ROM takes the place of the samples.
// Its data lines are mixed up. The program only adds up its bytes.
wire        at_prot = telephone & layer[5];
wire        prot_rd = io_rd & ~port[7] & at_prot;
reg  [7:0]  prot_raw = 0;
wire [7:0]  prot_q = {prot_raw[7], prot_raw[0], prot_raw[4], prot_raw[1], prot_raw[5], prot_raw[2], prot_raw[6], prot_raw[3]};

wire        blit_busy, flip, show;

// For tests: MAME reads a port half a microsecond before the end of the bus cycle
reg [4:0] busy_age = 0, busy_lag = 5'd6;
always @(posedge clk) busy_age <= blit_busy ? busy_lag : busy_age > (leap ? 5'd4 : 5'd1) ? busy_age - (leap ? 5'd4 : 5'd1) : 5'd0;
wire busy_seen = as_mame ? busy_age != 0 : blit_busy;

// The panel is a matrix of 5 x 6 keys. In_sel pulls the lines down; every line that is not 0 is off.
function [5:0] matrix(input [29:0] k, input [4:0] sel);
	matrix = (k[5:0] | {6{sel[0]}}) & (k[11:6] | {6{sel[1]}}) & (k[17:12] | {6{sel[2]}}) & (k[23:18] | {6{sel[3]}}) & (k[29:24] | {6{sel[4]}});
endfunction
// MAME: anything but a single line reads all of them
function one_line(input [4:0] sel);
	one_line = sel == 5'h1e || sel == 5'h1d || sel == 5'h1b || sel == 5'h17 || sel == 5'h0f;
endfunction
wire [4:0] lines = as_mame & ~one_line(in_sel[4:0]) ? 5'h00 : in_sel[4:0];
// Telephone Mahjong reads the panel also with the switch at JAMMA. MAME gives it the stick then.
wire       jamma = ~dsw[7] & (as_mame | ~telephone);

always @(posedge clk) begin
	din <= 8'hff;
	if (~iorq_n) begin
		casez (port)
			8'b0???????: din <= at_prot ? prot_q : voice_q;
			8'h9?:       din <= {in_sys, 1'b1, ~busy_seen};
			8'ha?:       din <= jamma ? {2'b11, stick} : {2'b11, matrix(panel1, lines)};
			8'hb?:       din <= jamma ? {2'b11, stick_start, 5'h1f} : {2'b11, matrix(panel2, lines)};
			8'hf?:       din <= port[0] ? 8'hff : dsw;
			default: ;
		endcase
	end
	else din <= at_ram ? ram_q : at_clut ? clut_cpu_q : at_pal ? (a[0] ? pal_hi_cpu : pal_lo_cpu) : main_q;
end

////////////////////   INTERRUPTS   ////////////////////

wire vbl_tick;

// MAME: exactly 60 Hz, starting with the reset
reg [20:0] frame = 0;
wire [20:0] frame_step = leap ? 21'd12 : 21'd3;
wire frame_end = frame >= 21'd2000000 - frame_step;
always @(posedge clk) if (run) frame <= reset ? 21'd0 : frame_end ? frame + frame_step - 21'd2000000 : frame + frame_step;
wire irq_tick = as_mame ? frame_end : vbl_tick;

// The interrupt routines read no port that could clear the request: it ends when the processor takes it
always @(posedge clk) begin
	if (irq_tick & run) irq <= 1;
	if (iack) irq <= 0;
	if (reset) irq <= 0;
end

// 20 MHz / 256 goes to a counter, which the program loads through port 0. It makes an NMI at 15.
reg [8:0] nmi_div = 0;
reg [3:0] nmi_cnt = 0;
wire [9:0] nmi_next = {1'b0, nmi_div} + (leap ? 10'd4 : 10'd1);
always @(posedge clk) if (run) begin
	if (nmi != 0) nmi <= nmi - 1'd1;
	nmi_div <= nmi_next[8:0];
	if (nmi_next[9]) begin
		nmi_cnt <= nmi_cnt + 1'd1;
		if (nmi_cnt == 4'd14 && ctrl[5]) nmi <= 5'd31;
	end
	if (out && port == 8'h00) nmi_cnt <= dout[7:4];
	if (reset) begin nmi_div <= 0; nmi_cnt <= 1; nmi <= 0; end
end

////////////////////   PICTURE   ////////////////////

wire        blit_rd;
wire [19:0] blit_addr;
wire [15:0] fb_addr;
wire [15:0] fb_din, fb_q, view_q;
wire        fb_we;
wire [10:0] clut_addr;
wire  [7:0] clut_q;

// Pictures: 1 Mbyte, and 64 Kbyte more in Mahjong Satsujin Jiken. Behind them they repeat.
wire        beyond = blit_addr[19] & (telephone | blit_addr[18:16] != 0);

reg         owner = 0, active = 0, cpu_want = 0, prot_old = 0;
wire        rd_ok = active & mem_rd_ok;

wire        blit_wr = out & port[7:4] == (telephone ? 4'h2 : 4'h5);

blitter blitter
(
	.clk(clk), .reset(reset), .run(run), .instant(as_mame), .leap(leap), .fast(fast_blit),
	.wr(blit_wr), .addr(port[2:0]), .din(dout), .bank(romsel), .scroll(scroll), .table_no(table_no),
	.clut_addr(clut_addr), .clut_q(clut_q),
	.busy(blit_busy), .flip(flip), .show(show),
	.rom_rd(blit_rd), .rom_addr(blit_addr), .rom_q(mem_q), .rom_ok(rd_ok & ~owner),
	.fb_addr(fb_addr), .fb_din(fb_din), .fb_we(fb_we), .fb_q(fb_q)
);

// 128 lookup tables of 16 entries
dpram #(11) clut (.clk(clk), .a_addr({mem_we ? table_no : 7'd0, a[3:0]}), .a_din(dout), .a_we(mem_we & at_clut), .a_dout(clut_cpu_q),
	.b_addr(clut_addr), .b_dout(clut_q));

// One word for the blitter, or for the protection ROM, which goes first. It is there in time, 16 clocks after the start
// of the read. Should it ever come later, the processor stands still until then.
reg prot_done = 0, prot_t3 = 0;
always @(posedge clk) begin
	if (active & owner & mem_rd_ok) prot_done <= 1;
	if (run & div[2:0] == 0) prot_t3 <= 1;
	if (~prot_rd) begin prot_done <= 0; prot_t3 <= 0; end
end
assign prot_late = prot_rd & prot_t3 & ~prot_done;

always @(posedge clk) begin
	prot_old <= prot_rd;
	if (prot_rd & ~prot_old) cpu_want <= 1;
	if (!active) begin
		if (cpu_want) begin active <= 1; owner <= 1; cpu_want <= 0; end
		else if (blit_rd & ~rd_ok & ~prot_rd) begin active <= 1; owner <= 0; end
	end
	else if (mem_rd_ok) begin
		active <= 0;
		if (owner) prot_raw <= voice_a[0] ? mem_q[15:8] : mem_q[7:0];
	end
	if (reset) cpu_want <= 0;
end
assign mem_rd = active;
assign mem_urgent = cpu_want | owner;
assign mem_rd_addr = owner ? {1'b0, 4'b1000, voice_a[16:1]} : {1'b0, blit_addr[19] & ~beyond, blit_addr[18:0]};

video_timing timing
(
	.clk(clk), .ce_dot(ce_dot), .leap(leap), .tall(telephone), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .narrow(narrow), .ce_pix(ce_pix), .h(h), .v(v),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .vbl_tick(vbl_tick)
);

wire       turned = flip ^ osd_flip;
wire [8:0] vx = h[8:0] ^ {9{turned}};
wire [7:0] vy = (v[7:0] ^ {8{turned}}) + scroll;
dpram #(16, 16) frame_buffer (.clk(clk), .a_addr(fb_addr), .a_din(fb_din), .a_we(fb_we), .a_dout(fb_q), .b_addr({vy, vx[8:1]}), .b_dout(view_q));

// Palette: 256 colours, even bytes -r, odd bytes gb
wire [7:0] pen = ~show ? 8'hff : vx[0] ? view_q[7:0] : view_q[15:8];
wire [7:0] pal_lo, pal_hi;
dpram #(8) palette_lo (.clk(clk), .a_addr(a[8:1]), .a_din(dout), .a_we(mem_we & at_pal & ~a[0]), .a_dout(pal_lo_cpu), .b_addr(pen), .b_dout(pal_lo));
dpram #(8) palette_hi (.clk(clk), .a_addr(a[8:1]), .a_din(dout), .a_we(mem_we & at_pal &  a[0]), .a_dout(pal_hi_cpu), .b_addr(pen), .b_dout(pal_hi));
reg [11:0] game_rgb;
always @(posedge clk) if (ce_pix) game_rgb <= {pal_lo[3:0], pal_hi};

marker marker (.clk(clk), .ce_pix(ce_pix), .telephone(telephone), .turned(turned), .tile(mark), .h(h), .v(v), .rgb_in(game_rgb), .rgb_out(rgb));

////////////////////   SOUND   ////////////////////

wire signed [15:0] fm;
wire fm_wr = io_wr & port[7:4] == 4'h8;
jtopl #(.OPL_TYPE(2)) ym3812
(
	.rst(reset), .clk(clk), .cen(cen_fm), .din(dout), .addr(port[0]),
	.cs_n(~fm_wr), .wr_n(~fm_wr), .dout(), .irq_n(), .snd(fm), .sample()
);

// FM and samples as loud against each other as in MAME; the mix of the board is not known.
// The sum goes through a capacitor: removes the constant part (about 10 Hz)
wire signed [18:0] mix = 19'($signed(fm)) + 19'($signed({1'b0, dac, 7'd0})) + 19'($signed({1'b0, dac, 5'd0}));
reg signed [31:0] level = 0;
wire signed [18:0] ac = mix - $signed(level[31:13]);
always @(posedge clk) if (div == 0) begin
	level <= level + {{13{ac[18]}}, ac};
	audio <= ac > 32767 ? 16'sd32767 : ac < -32768 ? 16'sh8000 : ac[15:0];
end

endmodule
