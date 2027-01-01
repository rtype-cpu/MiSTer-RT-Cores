//============================================================================
//  Koi Koi (Chubukiko / Best Data System) and Koi Koi Part 2 (Kiwako), 1982
//
//  Z80, one layer of 32 x 32 tiles in 3 planes, AY-3-8910 which also reads the
//  card keys. Everything comes from one crystal of 15.468 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The processor runs at a sixth of the crystal, which fits a video of a real board best; this
// differs from MAME, which has a quarter.
module koikoi_board
`ifdef VERILATOR
#(parameter K = 1)                    // clocks for each clock of the crystal
`else
#(parameter K = 3)
`endif
(
	input             clk,            // K x 15.468 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where the processor does something
	output            cpu_step,
`endif
	input             reset,
	input             pause_in,
	input             as_mame,        // simulation: picture rate, interrupt and processor clock of MAME
	input             cpu_fast,       // simulation: processor clock of MAME alone

	// 0000 program, 3000 tiles (planes 0, 1, 2), 6000 colour table PROM
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_dsw,         // 8000
	input       [7:0] in_sys,         // 9000
	input       [4:0] in_key,         // port B of the sound chip, active low
	output      [7:0] key_row,        // port A of the sound chip, active low
	// Koi Koi keeps 6400-67FF with a battery: credits and books
	input             battery,
	input             nv_wr,          // only in reset
	input       [9:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,
	output            nv_changed,
	output      [1:0] counter,        // 9001 coins, 9000 credits paid out

	input             turn,
	input       [3:0] h_adj, v_adj,
	input       [3:0] mark1, mark2,   // card to mark for each player, 0 none
	output            opposite,       // Koi Koi: the player has changed to the other side of the table

	output            ce_pix,
	output reg [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

localparam [3:0] DOT = 3 * K;
reg  [3:0] pdiv = 0;
reg        ce_dot = 0;
wire       hold;
always @(posedge clk) if (!hold) begin pdiv <= (pdiv == DOT - 1) ? 4'd0 : pdiv + 1'd1; ce_dot <= (pdiv == DOT - 1); end

// Pause begins and ends between two pictures, at the same place of the picture. The interrupt of the picture it begins with
// is kept, those until it ends are left out, so the game goes on as if there had been no pause.
wire       frame_end;
reg        pause = 0;
always @(posedge clk) if (reset) pause <= 0; else if (frame_end) pause <= pause_in;

// Processor: a sixth of the crystal, measured on Mr. Jong, a sister board. Half a clock for each step.
wire [3:0] cdiv = (as_mame | cpu_fast) ? 4'(2 * K) : 4'(3 * K);
reg  [3:0] cacc = 0;
reg        step = 0, half = 0;
always @(posedge clk) begin
	step <= 0;
	if (!pause) begin
		if (cacc >= cdiv - 1) begin cacc <= 0; step <= 1; half <= ~half; end
		else cacc <= cacc + 1'd1;
	end
end
wire cen_p = step &  half;
wire cen_n = step & ~half;

// Sound chip: an eighth
reg  [4:0] adiv = 0;
always @(posedge clk) if (!pause) adiv <= (adiv == 8 * K - 1) ? 5'd0 : adiv + 1'd1;
wire ce_ay = !pause && adiv == 0;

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

wire [8:0] h;
wire [7:0] v;
wire       line_start;
`ifdef VERILATOR
// MAME: 60 Hz, 257800 clocks of the crystal. The board needs 253440, the rest is waited for in the blanking
reg [12:0] extra = 0;
assign     hold = as_mame && v == 8'd248 && h == 9'd320 && extra != 13'd4360;
always @(posedge clk) if (v != 8'd248) extra <= 0; else if (hold) extra <= extra + 1'd1;
assign ce_pix = ce_dot & ~hold;
`else
assign hold   = 1'b0;
assign ce_pix = ce_dot;
`endif
koikoi_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);
assign frame_end = line_start & (v == 8'd239);
wire picture_end = frame_end & ~pause;

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m1_n, mreq_n, iorq_n, wr_n, rd_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(c_nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~mreq_n & ~wr_n;
wire iow_now = ~iorq_n & ~wr_n;
reg  mwr_old = 0, iow_old = 0;
always @(posedge clk) {mwr_old, iow_old} <= {mwr_now, iow_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;

wire sel_ram  = ma[15:12] == 4'h6;
wire sel_vram = ma[15:12] == 4'h7;
wire sel_out  = ma[15:12] == 4'h9;

wire [7:0] rom_q, ram_q, code_q, attr_q, ay_q;
always @(posedge clk) begin
	if (!iorq_n) mdi <= ay_q;
	else case (ma[15:12])
		4'h0, 4'h1, 4'h2: mdi <= rom_q;
		4'h6:    mdi <= ram_q;
		4'h7:    mdi <= ma[10] ? attr_q : code_q;
		4'h8:    mdi <= in_dsw;
		4'h9:    mdi <= in_sys;
		default: mdi <= 8'h00;
	endcase
end

dpram #(14) main_rom
(
	.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr < 15'h3000), .a_dout(),
	.b_addr(ma[13:0]), .b_dout(rom_q)
);

// The memories are cleared before the start, as MAME has them, but not what the battery keeps. Koi Koi also has its
// switches from the last time there, at 6420, and turns the picture by them before it reads the new ones.
reg  [10:0] clr = 0;
always @(posedge clk) clr <= reset ? clr + 1'd1 : 11'd0;
wire [10:0] ram_a = nv_wr ? {1'b1, nv_addr} : reset ? clr : ma[10:0];
wire        old_dsw = battery & (clr == 11'h420);
wire  [7:0] ram_d = nv_wr ? nv_din : reset ? (old_dsw ? in_dsw : 8'h00) : mdo;
wire        ram_w = nv_wr | (reset ? ~(battery & clr[10]) | old_dsw : mwr & sel_ram);
assign nv_changed = battery & ~reset & mwr & sel_ram & ma[10] & (ram_q != mdo);
wire  [9:0] pic_a;
wire  [7:0] pic_code, pic_attr;

dpram #(11) ram (.clk(clk), .a_addr(ram_a), .a_din(ram_d), .a_we(ram_w), .a_dout(ram_q), .b_addr({1'b1, nv_addr}), .b_dout(nv_dout));
dpram #(10) code_ram (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_vram & ~ma[10])), .a_dout(code_q), .b_addr(pic_a), .b_dout(pic_code));
dpram #(10) attr_ram (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_vram &  ma[10])), .a_dout(attr_q), .b_addr(pic_a), .b_dout(pic_attr));

// 9000-9007: eight outputs of one bit. 0 pays a credit out (Koi Koi), 1 coin counter, 5 colours of the table on,
// 6 turns the picture: Koi Koi for the other side of the table, both games by a switch, 7 interrupt on. The programs write 2 to 4 as well, their use is unknown.
// The program takes 7 away at the start of its interrupt and sets it at the end.
reg [7:0] latch = 0;
always @(posedge clk) begin
	if (mwr & sel_out) latch[ma[2:0]] <= mdo[0];
	if (as_mame) nmi <= picture_end ? 1'b1 : (cen_p & nmi_seen) ? 1'b0 : nmi;
	else if (!latch[7]) nmi <= 0;
	else if (picture_end) nmi <= 1;
	if (reset) begin latch <= 0; nmi <= 0; end
end
reg nmi_seen = 0;
always @(posedge clk) if (!nmi) nmi_seen <= 0; else if (cen_p) nmi_seen <= 1;
wire around = turn ^ (latch[6] & ~as_mame);                  // MAME doesn't know output 6
// The flip switch turns output 6 too, but that is for a monitor mounted the other way: the player sees no difference
assign opposite = latch[6] ^ (battery ? in_dsw[3] : in_dsw[6]);
assign counter = {latch[1], latch[0]};

// ---------------------------------------------------------------- sound

// The address lines are the control lines of the chip: A2 = BDIR, A0 = BC1.
// So port 7 sets its register, 6 writes, 3 reads and 2 does nothing.
wire ay_reg = iow & ma[2] &  ma[0];
reg  [3:0] ay_a = 0;
always @(posedge clk) if (!rst_n) ay_a <= 0; else if (ay_reg) ay_a <= mdo[3:0];
wire [7:0] chan_a, chan_b, chan_c;
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) psg     // levels and 16 envelope steps of the AY-3-8910, 1 kOhm load as in MAME
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay), .addr(ay_a), .cs_n(1'b0), .wr_n(~(iow & ma[2] & ~ma[0])), .din(mdo),
	.sel(1'b1), .dout(ay_q), .sound(), .A(chan_a), .B(chan_b), .C(chan_c), .sample(),
	.IOA_in(key_row), .IOA_out(key_row), .IOA_oe(), .IOB_in({3'b111, in_key}), .IOB_out(), .IOB_oe()
);
wire [9:0] tones = chan_a + chan_b + chan_c;

// The chip's outputs are never negative: a slow high pass takes the middle away, as the capacitor of an amplifier does
reg  signed [27:0] mean = 0;
reg          [7:0] hp = 0;
wire signed [15:0] tone = {1'b0, tones, 5'd0};
wire signed [16:0] diff = tone - $signed(mean[27:12]);
always @(posedge clk) begin
	if (ce_ay) begin
		hp <= hp + 1'd1;
		if (hp == 0) mean <= mean + diff;                    // 0.5 s
	end
	audio <= pause ? 16'sd0 : diff[15:0];
	if (!rst_n) mean <= 0;
end

// ---------------------------------------------------------------- picture

// Read during eight dots, shown in the next eight
assign pic_a = {v[7:3], h[7:3]} ^ {10{around}};
wire       same  = pic_attr[7] ^ around;                     // upside down, both ways
wire [11:0] gfx_a = {pic_attr[6], pic_code, v[2:0] ^ {3{same}}};
wire  [7:0] gfx_q[0:2];
generate
	genvar p;
	for (p = 0; p < 3; p = p + 1) begin : planes
		dpram #(12) tiles
		(
			.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:12] == p + 3), .a_dout(),
			.b_addr(gfx_a), .b_dout(gfx_q[p])
		);
	end
endgenerate
function [7:0] mirror(input [7:0] b);
	mirror = {b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7]};
endfunction

reg [7:0] sh[0:2];
reg [4:0] set;
reg [7:0] px, py;                                          // place of the dot in the picture memory
integer i;
always @(posedge clk) if (ce_pix) begin
	for (i = 0; i < 3; i = i + 1)
		if (h[2:0] == 7) sh[i] <= same ? mirror(gfx_q[i]) : gfx_q[i];
		else             sh[i] <= {sh[i][6:0], 1'b0};
	if (h[2:0] == 7) set <= pic_attr[4:0];
	px <= (h[7:0] - 8'd7) ^ {8{around}};
	py <= v ^ {8{around}};
end
wire [2:0] dot = {sh[2][7], sh[1][7], sh[0][7]};
`include "marker.vh"

// The table PROM (IC23) gives one of 16 colours to each dot of the 32 sets
reg [3:0] tab[0:255];
reg [3:0] entry;
reg       clear;                                           // a dot of value 0
always @(posedge clk) begin
	if (rom_wr && rom_addr[14:8] == 7'h60) tab[rom_addr[7:0]] <= rom_data[3:0];
	entry <= tab[{set, dot}];
	clear <= dot == 0;
end

// Entry 0 is the table itself, in coloured strips for hands, middle and prizes. These are the equations of the
// yellow PAL (IC8), whose dump is readable: it gets the number of the tile column plus one. Output 5 turns the
// strips on, without it the table is black. The PAL has nothing for column 31; a real machine shows blue there.
wire [4:0] x = px[7:3] + 5'd1;
wire edge_col = x == 1 || x == 2 || (x >= 7 && x <= 13) || (x >= 20 && x <= 26) || x == 31 || x == 0;
wire green    = (x >= 7 && x <= 13) || (x >= 20 && x <= 26);
wire line     = x == 6 || x == 27;
reg        tr, tg, tb;
always @(posedge clk) {tr, tg, tb} <= latch[5] ? {~edge_col, green, ~(green | line)} : 3'b000;

// The colours of the other entries were measured in a video of a real machine (youtube inc4tyuh4qk), all with the
// same factor. MAME's own guess is only for the comparison.
reg [23:0] real_rgb;
always @(*) case (entry)
	4'd0:    real_rgb = {tr ? 8'd245 : 8'd0, tg ? 8'd187 : 8'd0, tb ? (tr ? 8'd240 : 8'd255) : 8'd0};
	4'd1, 4'd4, 4'd13: real_rgb = {8'd225, 8'd230, 8'd231};   // white
	4'd2, 4'd12: real_rgb = {8'd227, 8'd211, 8'd0};           // yellow
	4'd3:    real_rgb = {8'd225, 8'd227, 8'd145};             // light yellow
	4'd5:    real_rgb = {8'd0,   8'd187, 8'd0};               // green
	4'd6:    real_rgb = {8'd0,   8'd197, 8'd221};             // cyan
	4'd7:    real_rgb = {clear && tr ? 8'd231 : 8'd127, clear && tr ? 8'd173 : 8'd190, 8'd235};   // light blue, lilac on a red or purple strip
	4'd8, 4'd9: real_rgb = {8'd228, 8'd130, 8'd228};          // pink
	4'd10:   real_rgb = {8'd230, 8'd0,   8'd0};               // red
	4'd14:   real_rgb = {8'd45,  8'd28,  8'd0};               // dark brown
	4'd15:   real_rgb = {8'd230, 8'd185, 8'd0};               // back of a card
	default: real_rgb = 24'd0;                                // 11 is not used
endcase

`ifdef VERILATOR
localparam [127:0] MAME_COL = 128'h0B_00_FF_2F_00_07_3F_8B_04_2F_10_B6_3F_06_FF_18;
wire [7:0] mc = MAME_COL[{entry, 3'b000} +: 8];
function [7:0] level(input [2:0] b);
	level = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
wire [23:0] mame_rgb = {level(mc[2:0]), level(mc[5:3]), level({mc[7:6], 1'b0})};
`endif

always @(posedge clk) begin
	rgb <= real_rgb ^ {24{marked}};
`ifdef VERILATOR
	if (as_mame) rgb <= mame_rgb;
`endif
end

endmodule
