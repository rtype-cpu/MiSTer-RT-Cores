//============================================================================
//  Futari Mahjong Ron II (Sanritsu, 1981)
//
//  Z80, 4 KB of static RAM shared with a picture of two layers of 32 x 28
//  characters, 8035 and AY-3-8910, and a ROM with four spoken words.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ron2_board
`ifdef VERILATOR
#(parameter MUL = 1)                  // clocks for each clock of the crystal of 15.46848 MHz
`else
#(parameter MUL = 2)
`endif
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where the processor does something
	output            cpu_step,
	input             snd_clk,
	output            snd_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,        // simulation: picture timing and sound port of MAME
	input       [5:0] mame_late,      // simulation: cycles until the interrupt
	input             fast,           // Z80 with a quarter of the crystal, as in MAME, not an eighth

	// 0000 program, 5000 sound program, 5800 voice, 6800 characters (4K), 7000 (4N), 7800 (4L),
	// 8000 colours (1N), 8020 colours (2N), 8120 colours (2M)
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	// two panels, active high: 0-13 A to N, 14 pon, 15 chi, 16 kan, 17 reach, 18 ron, 19 open reach, 20 nine tiles, 21 start 1, 22 start 2
	input      [22:0] panel1, panel2,
	input             coin,
	input       [7:0] dsw,            // see below, active low
`ifdef VERILATOR
	input             give,           // the program reads this instead
	input       [7:0] give_d,
`endif

	input             turn,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,        // 0 off, 1 6 %, 2 12 %
	input       [3:0] mark1, mark2,   // letter to mark for each player, 15 none
	input       [1:0] pitch,
	output            playing,        // somebody has paid

	output            ce_pix,
	output      [2:0] rgb,            // red, green, blue
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

wire [8:0] h, v;
wire       picture_end;
wire       hb, vb;
wire [1:0] mode;

localparam DOT = 3 * MUL;
reg  [2:0] pdiv = 0;
reg        ce_dot = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_dot <= (pdiv == DOT - 1); end

// The pause begins and ends only at one place of the picture, below the last line. So it always lasts whole pictures,
// and the interrupts that fall into it are left out: the game goes on as if there had been no pause
reg        hold = 0;
always @(posedge clk) if (reset) hold <= 0; else if (ce_dot && h == 0 && v == 9'd230) hold <= pause;

// half a clock of the Z80
reg  [2:0] cdiv = 0;
reg        step = 0, half = 0;
wire       now = cdiv >= (fast ? 2 * MUL - 1 : 4 * MUL - 1);
always @(posedge clk) begin
	step <= 0;
	if (!hold) begin
		cdiv <= now ? 3'd0 : cdiv + 1'd1;
		if (now) begin step <= 1; half <= ~half; end
	end
end
wire cen_p = step &  half;
wire cen_n = step & ~half;

reg  [7:0] mdi;
reg        nmi = 0;
reg        rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;

// The simulation gives the processor its inputs half a cycle early, so that
// nothing of it has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_nmi = 1;
reg [7:0] c_mdi = 0;
wire      c_n = ~c_p;
always @(posedge cpu_clk) begin
	if (step) c_p <= ~half;
	{c_mdi, c_nmi} <= {mdi, ~nmi};
end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n;
wire [7:0] c_mdi = mdi;
wire       c_nmi = ~nmi;
`endif

// ---------------------------------------------------------------- picture timing

ron2_timing timing
(
	.clk(clk), .ce_pix(ce_dot), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .mode(mode),
	.h(h), .v(v), .picture_end(picture_end),
	.hblank(hb), .vblank(vb), .hsync(hsync), .vsync(vsync)
);

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        mreq_n, iorq_n, wr_n, rd_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(c_nmi), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~mreq_n & ~wr_n;
wire iow_now = ~iorq_n & ~wr_n;
wire ior     = ~iorq_n & ~rd_n;
reg  mwr_old = 0, iow_old = 0;
always @(posedge clk) {mwr_old, iow_old} <= {mwr_now, iow_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;

wire sel_rom = ma < 16'h5000;
wire sel_ram = ma[15:12] == 4'h8;

// Ports. Each panel is four times four columns, in two ports
reg  [7:0] mux = 8'hFF, snd = 8'h00;
reg        nmi_on = 0;
reg        paid = 0, coin_ff = 0, coin_old = 0;

// Port 3 takes one of four lines low, and each panel answers in two ports
reg [7:0] keys[0:3];                                   // active high
integer r;
always @* begin
	{keys[0], keys[1], keys[2], keys[3]} = 32'd0;
	for (r = 0; r < 4; r = r + 1) if (!mux[r]) begin
		keys[0] = keys[0] | {2'd0, r == 0 ? panel1[12] : r == 1 ? panel1[13] : r == 2 ? panel1[15] : panel1[14], panel1[8 + r], 2'd0, panel1[4 + r], panel1[r]};
		keys[1] = keys[1] | {6'd0, r == 0 ? panel1[21] : r == 1 ? panel1[22] : r == 2 ? panel1[19] : panel1[20], r == 3 ? 1'b0 : panel1[16 + r]};
		keys[2] = keys[2] | {3'd0, panel2[8 + r], 2'd0, panel2[4 + r], panel2[r]};
		keys[3] = keys[3] | {3'd0, r == 3 ? 1'b0 : panel2[16 + r], 2'd0, r == 2 ? panel2[19] : r == 3 ? panel2[20] : 1'b0,
		                     r == 0 ? panel2[12] : r == 1 ? panel2[13] : r == 2 ? panel2[15] : panel2[14]};
	end
end
reg [7:0] port;
always @* case (ma[1:0])
	0: port = ~(keys[0] | {4'd0, ~dsw[1:0], 2'd0});
	1: port = ~(keys[1] | {2'd0, ~dsw[3], 2'd0, ~dsw[2], 2'd0});
	2: port = ~(keys[2] | {2'd0, ~dsw[5], 2'd0, ~dsw[4], 2'd0});
	3: port = ~(keys[3] | {2'd0, ~dsw[7], 1'b0, coin_ff, ~dsw[6], 2'd0});
endcase

wire [7:0] rom_q, ram_q;
always @(posedge clk) begin
	if (ior) mdi <= (ma[7:2] == 0) ? port : 8'hFF;
	else     mdi <= sel_rom ? rom_q : sel_ram ? ram_q : 8'hFF;
`ifdef VERILATOR
	if (ior && give) mdi <= give_d;
`endif
end

// The coin is held by a flip-flop until the program has counted it and writes to port 0: one credit for each coin,
// however long the switch is closed. MAME makes a short pulse of it.
// Added: presses that come too fast for that, or in a pause, wait for their turn. The board would lose them.
reg [3:0] owed = 0;
wire      press = coin & ~coin_old;
wire      serve = ~coin_ff & ~iow & (owed != 0);
always @(posedge clk) begin
	coin_old <= coin;
	if (serve) coin_ff <= 1;
	if (serve & ~press) owed <= owed - 1'd1;
	if (press & ~serve & ~&owed) owed <= owed + 1'd1;
	if (iow) case (ma[7:0])
		8'h00: coin_ff <= as_mame ? coin_ff : 1'b0;
		8'h03: mux <= mdo;
		8'h07: snd <= mdo;
		8'h0A: nmi_on <= mdo[4];
		default: ;
	endcase
	if (as_mame) coin_ff <= coin;
	if (reset) begin coin_ff <= 0; owed <= 0; mux <= 8'hFF; snd <= 8'h80 & {8{as_mame}}; nmi_on <= 0; end
end

// Interrupt at the end of the picture, when the program lets it
reg [5:0] nmi_wait = 0;
always @(posedge clk) begin
	if (as_mame) begin
		if (picture_end && !hold) nmi_wait <= mame_late;
		else if (cen_p && nmi_wait) nmi_wait <= nmi_wait - 1'd1;
		if (nmi_wait == 1 && nmi_on) nmi <= 1;
	end
	else if (picture_end && nmi_on && !hold) nmi <= 1;
	if (!nmi_on || reset) nmi <= 0;
end

// The program's own note that somebody has paid: 8401 bit 7. For the marker only
always @(posedge clk) if (reset) paid <= 0; else if (mwr && ma == 16'h8401) paid <= mdo[7];
assign playing = paid;

dpram #(15) main_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr < 16'h5000), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(rom_q)
);

// The memories are cleared before the start, as MAME has them. 8000 upper layer, 8800 lower layer, the rest for the program
reg  [11:0] clr = 0;
always @(posedge clk) if (!reset) clr <= 0; else clr <= clr + 1'd1;
wire [11:0] ram_a = reset ? clr : ma[11:0];
wire  [7:0] ram_d = reset ? 8'h00 : mdo;
wire        ram_w = reset | (mwr & sel_ram);
wire  [7:0] ram_work, map_u, map_l, map_uq, map_lq;
wire  [9:0] map_a;
reg   [1:0] part;
always @(posedge clk) part <= ram_a[11:10];
assign ram_q = part == 0 ? map_uq : part == 2 ? map_lq : ram_work;
dpram #(11) ram   (.clk(clk), .a_addr({ram_a[11], ram_a[9:0]}), .a_din(ram_d), .a_we(ram_w &  ram_a[10]), .a_dout(ram_work), .b_addr(11'd0), .b_dout());
dpram #(10) upper (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(ram_w & ram_a[11:10] == 0), .a_dout(map_uq), .b_addr(map_a), .b_dout(map_u));
dpram #(10) lower (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(ram_w & ram_a[11:10] == 2), .a_dout(map_lq), .b_addr(map_a), .b_dout(map_l));

// ---------------------------------------------------------------- sound

ron2_sound #(.MUL(MUL)) sound
(
	.clk(clk),
`ifdef VERILATOR
	.snd_clk(snd_clk), .snd_step(snd_step),
`endif
	.reset(~rst_n), .pause(hold), .as_mame(as_mame), .pitch(pitch), .cmd(snd),
	.rom_wr(rom_wr && rom_addr >= 16'h5000 && rom_addr < 16'h6800), .rom_addr(rom_addr[12:0] - 13'h1000), .rom_data(rom_data), .audio(audio)
);

// ---------------------------------------------------------------- picture

// Read during eight dots, shown in the next eight
wire [7:0] y = turn ? 8'd223 - v[7:0] : v[7:0];
wire [7:0] pic_b, pic_a1, pic_a2;
assign map_a = {y[7:3], h[7:3] ^ {5{turn}}};
wire load_b  = rom_wr && rom_addr[15:11] == 5'b01101;  // 6800
wire load_a1 = rom_wr && rom_addr[15:11] == 5'b01110;  // 7000
wire load_a2 = rom_wr && rom_addr[15:11] == 5'b01111;  // 7800
dpram #(11) rom_b  (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(load_b),  .a_dout(), .b_addr({map_l, y[2:0]}), .b_dout(pic_b));
dpram #(11) rom_a1 (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(load_a1), .a_dout(), .b_addr({map_u, y[2:0]}), .b_dout(pic_a1));
dpram #(11) rom_a2 (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(load_a2), .a_dout(), .b_addr({map_u, y[2:0]}), .b_dout(pic_a2));
function [7:0] mirror(input [7:0] b);
	mirror = {b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7]};
endfunction

reg [7:0] sb, s1, s2;
reg [4:0] group_u, group_l;                    // the colour belongs to eight characters in a row
reg [7:0] px, py;                              // place of the dot in the picture memory
always @(posedge clk) if (ce_dot) begin
	if (h[2:0] == 7) begin
		sb <= turn ? mirror(pic_b)  : pic_b;
		s1 <= turn ? mirror(pic_a1) : pic_a1;
		s2 <= turn ? mirror(pic_a2) : pic_a2;
		group_u <= map_u[7:3];
		group_l <= map_l[7:3];
	end
	else begin sb <= {sb[6:0], 1'b0}; s1 <= {s1[6:0], 1'b0}; s2 <= {s2[6:0], 1'b0}; end
	px <= (h[7:0] - 8'd7) ^ {8{turn}};
	py <= y;
end
wire [2:0] dot = {s1[7], s2[7], sb[7]};

// PROM 2N gives the colour of a dot that comes from ROM 4N alone, PROM 2M that of all others. Where both ROMs have a
// dot, the two PROMs agree. The lower layer uses the upper half of the PROM. 1N only reorders the bits.
reg [3:0] prom_n[0:255], prom_m[0:255];
reg [7:0] prom_c[0:31];
reg [3:0] pen;
reg [7:0] col;
wire [15:0] pa_n = rom_addr - 16'h8020, pa_m = rom_addr - 16'h8120;
always @(posedge clk) begin
	if (rom_wr && pa_n < 16'd256) prom_n[pa_n[7:0]] <= rom_data[3:0];
	if (rom_wr && pa_m < 16'd256) prom_m[pa_m[7:0]] <= rom_data[3:0];
	if (rom_wr && rom_addr[15:5] == 11'b1000_0000_000) prom_c[rom_addr[4:0]] <= rom_data;
	pen <= (dot[2:1] == 2'b10) ? prom_n[{3'b000, group_u}] : dot[1] ? prom_m[{3'b000, group_u}] : dot[0] ? prom_m[{3'b100, group_l}] : 4'd0;
	col <= prom_c[{1'b0, pen}];
end

`include "marker.vh"

shorter #(.MUL(MUL)) shorten
(
	.clk(clk), .ce(ce_dot), .mode(mode), .h(h), .v(v), .c({~col[1], ~col[2] & ~marked, ~col[3]}), .c_hb(hb), .c_vb(vb),
	.ce_pix(ce_pix), .o(rgb), .o_hb(hblank), .o_vb(vblank)
);

endmodule
