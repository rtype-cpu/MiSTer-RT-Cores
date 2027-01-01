//============================================================================
//  Field Goal (Taito, 1979): CPU board and game board
//
//  Written from Taito's drawings AAR02192 (CPU board) and AFR00002 (game and
//  sound board). "clk" is four times the crystal of 10.065 MHz.
//
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The interrupt comes in lines 128 and 256, from Taito's drawing of the game board in the
// manual; this differs from MAME, which has a third one in line 0.
//
// The processor runs at 1.438 MHz with the jumpers as they are drawn in the manual; this
// differs from MAME, which has 1.0065 MHz.
//
// The picture has 262 lines, from the counters drawn in the manual; this differs from MAME,
// which has 263.
module fgoal_board #(parameter MAME = 0, DIV = 4)      // MAME: processor clock, interrupts and 128V come from the test bench
(
	input             clk,
	input             reset,
	input             pause,      // asked for
	output reg        paused,     // it stands still
	input             slow,       // jumpers J4 to J6 for a 1 MHz processor

	input             rom_wr,
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,        // tilt and switches
	input       [6:0] in1,        // table, coinage, language, start 2, start 1, coin, unused
	input       [7:0] pad1, pad2, // 16-252, the line in which the ramp reaches the voltage of the control

	input             flip,       // added: turns the finished picture
	input signed [3:0] h_adj, v_adj,

	output reg        ce_pix,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output            frame,
	output signed [15:0] audio,

	input             sim_ce, sim_irq, sim_v128
);

////////////////////   10.065 MHz, picture counters   ////////////////////

reg  [1:0] div = 0;
reg        ck5 = 0;                           // 5MCK
reg  [8:0] h = 0, v = 0;                      // 320 x 262
wire       ce10 = div == DIV - 1;
wire       pix  = ce10 & ck5;                 // 5MCK falls, H counts on
wire       hbl  = h[8];
wire       vbl  = v[8] | (v[7:4] == 0);       // latch 4 of M44: from line 256 to line 15
wire       h_end = h == 9'd319;

always @(posedge clk) begin
	div <= ce10 ? 2'd0 : div + 1'd1;
	if (ce10) ck5 <= ~ck5;
	if (pix) begin
		h <= h_end ? 9'd0 : h + 1'd1;
		if (h == 9'd255) v <= v == 9'd261 ? 9'd0 : v + 1'd1;
	end
end
// A pause and new picture positions begin and end only here, in the middle of line 144: far from both syncs, from the
// interrupts and from the changes of 128V. After a pause the game goes on at the same place of the picture.
wire fixed_point = pix && h == 9'd100 && v == 9'd144;
reg signed [3:0] h_pos = 0, v_pos = 0;
initial paused = 0;
always @(posedge clk) begin
	if (fixed_point) begin h_pos <= h_adj; v_pos <= v_adj; paused <= pause; end
	if (reset) paused <= 0;
end
assign frame = pix && h == 9'd255 && v == 9'd255;

////////////////////   processor clock   ////////////////////
// M65 (74176) divides the crystal, loaded again at every half: 3 ticks phase 1, 4 ticks phase 2 = 1.4379 MHz as the
// jumpers J4 to J6 are drawn, for the 68A00 of the parts list. Set for a 1 MHz processor ("slow") it is 5 and 5.
// Phase 2 of an access to the picture memory waits until the memory is free: from the middle of dot 0 to the
// middle of dot 2 of each group of 8 dots, and all the time while the picture is blank (M51, M57).

reg        slot = 0, ph2 = 0;
reg  [2:0] tick = 0;
wire       tv_sel;
wire       slot_n = (~ck5) ? (((hbl | vbl) & slot) | (h[2:1] == 0)) : slot;
reg        held = 0;                          // phase 2 waits
wire       cpu_ce = MAME ? sim_ce : ce10 & ph2 & ~held & (tick == 0) & ~paused;

always @(posedge clk) if (ce10) begin
	slot <= slot_n;
	if (paused) ;                             // a whole number of pictures: slot has the same value again
	else if (held) begin
		if (slot_n) begin held <= 0; tick <= slow ? 3'd4 : 3'd3; end
	end
	else if (tick != 0) tick <= tick - 1'd1;
	else if (!ph2) begin
		ph2 <= 1; tick <= slow ? 3'd4 : 3'd3;
		if (tv_sel & ~slot_n) held <= 1;
	end
	else begin ph2 <= 0; tick <= slow ? 3'd4 : 3'd2; end
end

wire [15:0] a;
wire  [7:0] d;
reg   [7:0] q;
wire        rw, vma, sync;
reg         irq = 0, nmi = 0;
cpu6800 cpu
(
	.clk(clk), .ce(cpu_ce), .reset(reset), .irq(irq), .nmi(nmi),
	.din(q), .addr(a), .dout(d), .rw(rw), .vma(vma), .sync(sync)
);

////////////////////   addresses   ////////////////////

wire low   = vma & (a[15:13] == 3'd0);
wire io    = low & (a[9:4] == 6'h0F);
wire ram   = low & ~io;
assign tv_sel = vma & (a[15:14] == 2'b01);
wire gs    = vma & (a[15:13] == 3'd4);
wire wr    = cpu_ce & ~rw;
wire rd    = cpu_ce & rw;

wire  [7:0] ram_q, tv_q, rom_q, pix_q;
dpram #(.AW(10)) work (.clk(clk), .a_addr(a[9:0]), .a_din(d), .a_we(wr & ram), .a_dout(ram_q), .b_addr(10'd0), .b_dout());
wire [12:0] pix_a;
dpram #(.AW(14)) tvram (.clk(clk), .a_addr(a[13:0]), .a_din(d), .a_we(wr & tv_sel), .a_dout(tv_q), .b_addr({1'b0, pix_a}), .b_dout(pix_q));

// program: 0000-1FFF at A000 and E000, 2000-27FF (second program only) at D800
wire        ld_prg = rom_wr & (rom_addr < 14'h2800);
wire [13:0] prg_a  = a[13] ? {1'b0, a[12:0]} : {3'b100, a[10:0]};
dpram #(.AW(14)) prg (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(ld_prg), .a_dout(), .b_addr(prg_a), .b_dout(rom_q));

////////////////////   registers   ////////////////////

reg  [7:0] row = 0, col = 0, ball_y = 0, ball_x = 0, snd1 = 0;
reg  [5:0] snd2 = 0;
reg  [1:0] color = 0;
reg [14:0] sh = 0;
wire       player = snd2[0];                  // CX0
wire [7:0] shq   = sh >> (~col[2:0]);
reg  [7:0] knob = 8'h80;
wire       v128 = MAME ? sim_v128 : v[7];

always @(posedge clk) begin
	if (wr & io) case (a[3:2])
		0: if (a[0]) col <= d; else begin row <= d; sh <= {8'd0, sh[14:8]}; end
		1: sh <= {d, sh[14:8]};
		2: snd1 <= d;
		3: snd2 <= d[5:0];
	endcase
	if (wr & gs) case (a[2:0])
		0: ball_y <= d;
		1: ball_x <= d;
		2: color <= d[1:0];
		default: ;
	endcase
	if (reset) begin snd1 <= 0; snd2 <= 0; row <= 0; col <= 0; ball_x <= 0; ball_y <= 0; color <= 0; sh <= 0; end
end

// Interrupts: M65 on the game board. IRQ when 64V falls (lines 128 and 256), NMI when the coin switch closes
reg i_old = 0, c_old = 0;
wire i_clk = MAME ? sim_irq : ~v[6];
wire c_clk = ~in1[1];
always @(posedge clk) begin
	i_old <= i_clk; c_old <= c_clk;
	if (rd & io & (a[3:2] == 3)) irq <= 0;
	if (rd & io & (a[3:2] == 2)) nmi <= 0;
	if (i_clk & ~i_old & ~paused) irq <= 1;
	if (c_clk & ~c_old) nmi <= 1;
	if (reset) begin irq <= 0; nmi <= 0; end
end

// Control: a ramp starts in line 16, and the number of the line in which it passes the control is kept (M51, M62)
wire [7:0] pad = player ? pad2 : pad1;
always @(posedge clk) begin
	if (MAME) knob <= pad;
	else if (pix && h == 9'd128 && !vbl && !paused && (v[7:0] == pad || v[7:0] == 8'd252)) begin
		if (v[7:0] == pad || pad > 8'd252 || pad < 8'd16) knob <= v[7:0];
	end
end

reg [7:0] io_q;
always @(*) case (a[3:0])
	4'h0: io_q = row;
	4'h1: io_q = knob;
	4'h2: io_q = in0;
	4'h3: io_q = {v128, in1};
	4'h4: io_q = {3'b010, row[7:3]};
	4'h5: io_q = {row[2:0], col[7:3]};
	4'h6: io_q = shq;
	4'h7: io_q = {shq[0], shq[1], shq[2], shq[3], shq[4], shq[5], shq[6], shq[7]};
	default: io_q = 8'h00;
endcase

always @(posedge clk)
	q <= io ? io_q : low ? ram_q : tv_sel ? tv_q : (a[15] & (a[13] | a[14:11] == 4'b1011)) ? rom_q : 8'h00;   // nothing answers: 0, see README (8003)

////////////////////   picture   ////////////////////
// The first 8 dots of a line show no bitmap: a byte is fetched while the one before is shown. So the last 8 of the
// 256 dots in the memory never reach the picture.

wire [7:0] hx = flip ? ~h[7:0] : h[7:0];
wire [7:0] vy = flip ? 8'd15 - v[7:0] : v[7:0];         // 271 - v
wire [7:0] sx = hx - 8'd8;
wire       on = hx >= 8'd8;
wire [7:0] cx = on ? sx : hx;
assign pix_a  = {vy, sx[7:3]};

// colour overlay, 4 x 4 dots; turned for player 2 on a table
wire       turn = player & in1[6];
wire [7:0] ox = cx ^ {8{turn}}, oy = turn ? 8'd15 - vy : vy;
wire [3:0] ov_q;
wire       ld_ov = rom_wr & (rom_addr >= 14'h2800) & (rom_addr < 14'h3800);
wire [13:0] ld_oa = rom_addr - 14'h2800;
dpram #(.AW(12), .DW(4)) overlay (.clk(clk), .a_addr(ld_oa[11:0]), .a_din(rom_data[3:0]), .a_we(ld_ov), .a_dout(), .b_addr({oy[7:2], ox[7:2]}), .b_dout(ov_q));

// colours: two PROMs of 4 bits, only the half for colour monitors is used (J1)
wire [3:0] c9_q, c10_q;
wire [7:0] pal_a = {1'b1, player, color, ov_q};
dpram #(.AW(8), .DW(4)) prom9  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(rom_wr & (rom_addr[13:8] == 6'h38)), .a_dout(), .b_addr(pal_a), .b_dout(c9_q));
dpram #(.AW(8), .DW(4)) prom10 (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(rom_wr & (rom_addr[13:8] == 6'h39)), .a_dout(), .b_addr(pal_a), .b_dout(c10_q));
wire [5:0] prom = ~{c10_q[1:0], c9_q};

// ball: a window of 8 x 8 dots in one colour. In the first 8 columns the comparators also match while the line
// is blank, which makes the window lower
wire [7:0] bdx = sx - ball_x, bdy = vy - ball_y;
wire [3:0] blines = ball_x[7:3] != 0 ? 4'd8 : ball_x[2] ? 4'd4 : 4'd1;
wire       ball = (bdx[7:3] == 0) & (sx >= ball_x) & (vy >= ball_y) & (bdy < {4'd0, blines});
wire       lit  = on & pix_q[sx[2:0]];

// 7416 outputs with 270 ohm to +5 V: bit 1 straight, bit 0 through 330 ohm
localparam [7:0] FULL = 8'd255, MID = 8'd158, BACK = 8'd121;
function [7:0] level(input [1:0] b);
	level = !b[1] ? 8'd0 : b[0] ? FULL : MID;
endfunction

reg [23:0] dot;
always @(posedge clk)
	dot <= !lit ? (ov_q[3] ? 24'd0 : {8'd0, BACK, 8'd0}) :
	       ball ? {FULL, MID, 8'd0} : {level(prom[5:4]), level(prom[3:2]), level(prom[1:0])};

// sync: 16 dots from dot 272 on, 8 lines from line 0 on; moved by the position settings
wire [8:0] hs0 = 9'd272 + {{5{h_pos[3]}}, h_pos} + {{5{h_pos[3]}}, h_pos};
wire [8:0] vs0 = v_pos[3] ? 9'd262 + {{5{v_pos[3]}}, v_pos} : {5'd0, v_pos};
wire [8:0] vs1 = v_pos[3] ? {{5{v_pos[3]}}, v_pos} + 9'd8 : {5'd0, v_pos} + 9'd8;
always @(posedge clk) begin
	ce_pix <= pix;
	if (pix) begin
		rgb <= (hbl | vbl) ? 24'd0 : dot;
		hblank <= hbl; vblank <= vbl;
		hsync <= (h >= hs0) & (h < hs0 + 9'd16);
		if (h == hs0) begin
			if (v == vs0) vsync <= 1;
			else if (v == vs1) vsync <= 0;
		end
	end
end

fgoal_sound sound
(
	.clk(clk), .ce10(ce10), .reset(reset), .pause(paused),
	.v(v[7:0]), .snd1(snd1), .snd2(snd2), .audio(audio)
);

endmodule
