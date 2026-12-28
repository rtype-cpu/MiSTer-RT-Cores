//============================================================================
//  Indy 800 (Kee Games / Atari, 1975): sync, score and coin boards and the
//  eight car boards. Written from the drawings in the manual TM-026
//
//  MAME marks this game as not working, and two of its PROMs were never read:
//  003188 (check points, score windows) and 003189 (the track) are recreated
//  from the figures in the manual.
//
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module indy800
(
	input             clk,           // 57.27 MHz, four times the crystal
	input             reset,
	input             pause,
	output reg        hold,          // the machine stands still

	// players, [0] is car 1
	input       [7:0] coin,
	input       [7:0] wa, wb, gas, brake, horn,
	// the attendant's panel
	input             panel,         // 1: the panel starts the games, 0: the coins do
	input             start,
	input       [7:0] free,          // the panel lets a car in without a coin
	input       [1:0] playtime,      // position of the pot on the coin board
	input       [1:0] test,          // jumper of the score board: normal, dots, white, black

	input             flip,
	input signed [3:0] hpos, vpos,

	output            ce_pix,
	output reg        hblank, vblank, hsync, vsync,
	output reg [23:0] rgb,

	output     [39:0] speed,         // for the sound
	output      [7:0] skid, crash, tone, quiet,

	input             dl_wr,         // 000-1FF 003186, 200-21F 003187, 220-23F 003188, 240-33F 003189
	input       [9:0] dl_addr,
	input       [7:0] dl_data
`ifdef SIM
	, output dbg_ce, output [18:0] dbg_a, output [39:0] dbg_b, dbg_rot, output [7:0] dbg_col, output [23:0] dbg_chk, dbg_ten
`endif
);


reg [1:0] ph = 0;
`ifdef FASTSIM
wire ce = 1;                                                     // quick test: one clock a dot, the memories answer at once
`else
always @(posedge clk) ph <= ph + 1'd1;
wire ce = ph == 3;
`endif
assign ce_pix = ph == 0;

// MAME rounds the crystal to 69.8 ns a clock: the quick test, which is compared with it, needs its timers in the same clocks
`ifdef MAMETIME
`define TIME(n) (n + n * 604 / 1000000)
`else
`define TIME(n) (n)
`endif

//////////////////////////// raster: 908 clocks (116 to 1023), 263 lines. Never stops, also not while loading

reg [9:0] h /*verilator public_flat_rw*/ = 10'd116;
reg [8:0] v /*verilator public_flat_rw*/ = 0;
reg       vres /*verilator public_flat_rw*/ = 0, vs /*verilator public_flat_rw*/ = 0, lat32 = 0;
wire      hend = &h;
wire      vgate = vs | vres;                                     // VSYNC
always @(posedge clk) if (ce) begin
	h <= hend ? 10'd116 : h + 1'd1;
	if (hend) v <= vres ? 9'd0 : v + 1'd1;
	if (h == 10'd511) begin
		vres <= v[8] & v[2] & v[1];                                // line 262 ends the frame
		if (v[8] & v[2] & v[1]) v <= 0;
	end
	if (vres) vs <= 1; else if (v[2]) vs <= 0;
	if (~h[9]) lat32 <= 0; else if (h[5]) lat32 <= 1;
end
wire hs_board = ~h[9] & h[8] & ~h[7] & ~h[6];
wire vclock   = ~v[8] & ~vgate & h[4] & hs_board;
wire bounds   = ~h[9] & h[8] & ~h[7];

// the flash clock: a decade counter of the frames
reg [3:0] fl = 0;
reg       vres_o = 0;
wire      flash = fl[3];
always @(posedge clk) if (ce) begin
	vres_o <= vres;
	if (vres_o & ~vres & ~hold) fl <= fl == 9 ? 4'd0 : fl + 1'd1;
	if (reset) fl <= 0;
end

// COMP RESET CLOCK: eight pulses, twelve lines apart, that line up the cars at the start
reg [1:0] thr = 0;
reg       v1_o = 0, crk_o = 0, first = 0;
reg [7:0] crc = 0;
wire      crk = h[9] & v[0] & v[1] & thr[1] & lat32;
always @(posedge clk) if (ce) begin
	v1_o <= v[1]; crk_o <= crk;
	if (v1_o & ~v[1]) thr <= {thr[0], thr == 0};
	if (crk & ~crk_o) begin first <= 1; crc <= {crc[6:0], first}; end
	if (vgate | reset) begin thr <= 0; first <= 0; crc <= 0; end
end

// the pause begins and ends in the middle of line 130
always @(posedge clk) begin
	if (ce && v == 130 && h == 10'd512) hold <= pause;
	if (reset) hold <= 0;
end

//////////////////////////// PROMs of the sync board

reg [7:0] cprom[0:31];
reg [3:0] track[0:255];
reg [7:0] cp;
reg [3:0] tr;
always @(posedge clk) begin
	if (dl_wr && dl_addr[9:5] == 5'h11) cprom[dl_addr[4:0]] <= dl_data;
	if (dl_wr && dl_addr >= 10'h240 && dl_addr < 10'h340) track[dl_addr[7:0] - 8'h40] <= dl_data[3:0];
`ifndef FASTSIM
	cp <= cprom[{v[7:6], h[8:6]}];
	tr <= track[{v[7:3], h[8:6]}];
`endif
end
`ifdef FASTSIM
always @* begin cp = cprom[{v[7:6], h[8:6]}]; tr = track[{v[7:3], h[8:6]}]; end
`endif
wire dot    = tr[2'd3 - h[5:4]] & h[3] & h[2] & h[9] & v[1] & ~v[2];
wire sps    = cp[2];
wire swin   = (h[9] ^ sps) & cp[1] & v[5] & (cp[0] ^ (sps ? h[5] : v[4]));
wire digit  = v[4] ^ h[5];
wire s_rst;                                                      // SCORE RESET
wire border = h[7] & ~h[9] & ~swin & s_rst & ~flash;             // white edges flash while the machine waits for the start
wire rt     = dot | border;
// a dot at the very end of a line lasts half a clock longer, until the counter is loaded: a car that starts right after it still touches it
reg  rt_d   = 0;
wire touch  = rt | (rt_d & h == 10'd116);
always @(posedge clk) if (ce) rt_d <= rt;

//////////////////////////// coin board

// The coin switches and the panel's Start stand still during a pause. A press that begins in a pause counts after it, and a press
// that a pause cuts off still lasts long enough for the coin board
localparam [17:0] LEAST = 18'd171818;                            // 12 ms
wire [8:0] btn = {start, coin};
reg  [8:0] btn_o = 0, held = 0, wait_b = 0, more_b = 0;
wire [8:0] now_b = hold ? held : btn | wait_b | more_b;
wire [7:0] coin_b  = now_b[7:0];
wire       start_b = now_b[8];
reg [17:0] left[0:8];
integer    k;
always @(posedge clk) if (ce) begin
	btn_o <= btn;
	held  <= now_b;
	for (k = 0; k < 9; k = k + 1) begin
		if (~hold) begin
			if (left[k] != 0) left[k] <= left[k] - 1'd1; else more_b[k] <= 0;
			if (wait_b[k]) begin wait_b[k] <= 0; more_b[k] <= 1; left[k] <= LEAST; end
		end
		if (btn[k] & ~btn_o[k]) wait_b[k] <= 1;
	end
	if (reset) begin wait_b <= 0; more_b <= 0; end
end

wire [7:0] crd;                                                  // this car has paid
wire       play, credit, endgame;
reg  [7:0] paid = 0;
assign crd = paid | free;
wire       credit1 = |crd;

localparam [17:0] DEB = `TIME(64'd143180);                              // a coin has to stay 10 ms
reg [17:0] ct[0:7];
integer i;
always @(posedge clk) if (ce) begin
	if (~hold) for (i = 0; i < 8; i = i + 1) begin
		if (!coin_b[i]) ct[i] <= 0;
		else if (ct[i] != DEB) ct[i] <= ct[i] + 1'd1;
		if (endgame) paid[i] <= 0;
		else if (coin_b[i] && ct[i] == DEB) paid[i] <= 1;
	end
	if (reset) paid <= 0;
end

// the "1 second" timer: 555, 220K + pot 0 to 1M, 220K, 1 uF
reg [24:0] tm = 0;
reg        th = 1, th_o = 1;
reg [24:0] t_hi;
localparam [24:0] T_LO = `TIME(64'd3348928), T_FIRST = `TIME(64'd14785788);
always @(posedge clk) case (playtime)
	0:       t_hi <= `TIME(64'd11033350);                                 // middle: a game of 120 s
	1:       t_hi <= `TIME(64'd8098951);                                  // 96 s
	2:       t_hi <= `TIME(64'd5164548);                                  // 71 s
	default: t_hi <= `TIME(64'd16902158);                                 // 170 s
endcase
always @(posedge clk) if (ce) begin
	th_o <= th;
	if (~hold) begin
		if (tm != 0) tm <= tm - 1'd1;
		else begin th <= ~th; tm <= th ? T_LO : t_hi; end
	end
	if (reset) begin th <= 1; tm <= T_FIRST; end
end

reg [7:0] cdl = 0;                                               // CREDIT with a small delay
reg       cr = 0;
reg [6:0] secs = 0;
reg       over = 0, play1 = 0, credit2 = 0, start_o = 0;
assign endgame = over;
assign credit  = panel ? credit2 : credit1;
assign play    = panel ? credit2 : play1;
assign s_rst   = panel ? start_b : ~over & ~play1 & credit1;
always @(posedge clk) if (ce) begin
	if (credit == cr) cdl <= 0; else if (cdl == 8'd164) begin cr <= credit; cdl <= 0; end else cdl <= cdl + 1'd1;
	start_o <= start_b;
	if (~hold) begin
		if (th & ~th_o) begin                                      // 8 periods to get ready, the game ends after 128
			secs <= secs + 1'd1;
			if (secs == 7'd7)  play1 <= 1;
			if (secs == 7'd127) over <= 1;
		end
		if (~cr) begin secs <= 0; play1 <= 0; end
		if (over & ~th & th_o) over <= 0;
		if (start_b & ~start_o) credit2 <= credit1;
		if (over | ~credit1) credit2 <= 0;
	end
	if (reset) begin secs <= 0; play1 <= 0; over <= 0; credit2 <= 0; cr <= 0; end
end

wire [7:0] car;
reg  [7:0] clr = 8'hFF, crc_o = 0;
wire       out = bounds | vgate | start_b;
wire [7:0] attract = ~({8{play}} & crd);
assign quiet = attract;
always @(posedge clk) if (ce) begin
	crc_o <= crc;
	for (i = 0; i < 8; i = i + 1) begin
		if (crc[i] & ~crc_o[i]) clr[i] <= ~crd[i] & credit;        // a car without a coin does not take part
		if (coin_b[i] | (car[i] & out)) clr[i] <= 1;
	end
	if (reset) clr <= 8'hFF;
end

//////////////////////////// the cars

reg vr_d = 0;
always @(posedge clk) if (ce) vr_d <= vres;

genvar g;
generate for (g = 0; g < 8; g = g + 1) begin : cars
	car board
	(
		.clk(clk), .ce(ce), .init(reset), .hold(hold),
		.clear(clr[g]), .attract(attract[g]), .vclock(vclock), .vreset(vr_d), .rt(touch), .other(|(car & ~(8'd1 << g))), .next(car[g ^ 1]),
		.wa(wa[g]), .wb(wb[g]), .gas(gas[g]), .brake(brake[g]), .horn(horn[g]),
		.pix(car[g]), .speed(speed[g*5 +: 5]), .skid(skid[g]), .crash(crash[g]), .tone(tone[g]),
`ifdef SIM
		.dbg_rot(dbg_rot[g*5 +: 5]), .dbg_col(dbg_col[g]),
`endif
		.rom_wr(dl_wr && !dl_addr[9]), .mot_wr(dl_wr && dl_addr[9:5] == 5'h10), .dl_addr(dl_addr[8:0]), .dl_data(dl_data)
	);
end endgenerate

//////////////////////////// score board

// every car has to pass the five check points in turn; a lap is two points a check point
reg  [2:0] chk[0:7], ten[0:7];
wire [7:0] hit;
reg  [7:0] hit_o = 0;
generate for (g = 0; g < 8; g = g + 1) begin : check
	assign hit[g] = car[g] & cp[3'd7 - chk[g]];
	always @(posedge clk) if (ce) begin
		if (~hold) begin
			hit_o[g] <= hit[g];
			if (hit_o[g] & ~hit[g]) begin
				chk[g] <= chk[g] == 4 ? 3'd0 : chk[g] + 1'd1;
				if (chk[g] == 4) ten[g] <= ten[g] + 1'd1;
			end
		end
		if (s_rst | reset) begin chk[g] <= 0; ten[g] <= 0; end
	end
end endgenerate

wire [2:0] area = {v[7:6], h[8]};
reg  [2:0] who;                                                  // whose score is drawn here
always @* case (area) 0: who = 0; 1: who = 1; 2: who = 2; 3: who = 7; 4: who = 3; 5: who = 6; 6: who = 5; default: who = 4; endcase
wire [5:0] pts = {ten[who], chk[who]};

// the score of the leader flashes
reg  [5:0] high = 0;
reg  [2:0] lead = 0;
reg        any = 0, lck_o = 1;
wire       lck = ~(h[7] & ~h[6] & (pts > high));
always @(posedge clk) if (ce) begin
	if (~hold) begin
		lck_o <= lck;
		if (lck & ~lck_o) begin high <= pts; lead <= area; any <= 1; end
	end
	if (s_rst | reset) begin high <= 0; lead <= 0; any <= 0; end
end

// digits: 7448 and the segment gates
wire [3:0] num = digit ? {1'b0, pts[5:3]} : {pts[2:0], 1'b0};
reg  [6:0] sg;                                                   // a b c d e f g
always @* begin
	case (num)
		0: sg = 7'b1111110; 1: sg = 7'b0110000; 2: sg = 7'b1101101; 3: sg = 7'b1111001; 4: sg = 7'b0110011; 5: sg = 7'b1011011;
		6: sg = 7'b0011111; 7: sg = 7'b1110000; 8: sg = 7'b1111111; 9: sg = 7'b1110011; default: sg = 0;
	endcase
	if (any & flash && lead == area) sg = 0;
end
wire sa = sg[6], sb = sg[5], sc = sg[4], sd = sg[3], se = sg[2], sf = sg[1], sG = sg[0];
wire b_on = (h[4] | h[3]) && v[3:1] != 2 && v[3:1] != 5;         // B2: the lines of the bars across
wire a_on = (v[2] | v[3]) && h[4:2] != 2 && h[4:2] != 5;         // A2: the same for the scores on their side
function m4(input [1:0] s, input a, b, c, d); m4 = s == 0 ? a : s == 1 ? b : s == 2 ? c : d; endfunction
wire b1a = b_on & m4(v[3:2], sd, sG, sG, sa), b1b = b_on & m4(v[3:2], sa, sG, sG, sd);
wire d1a = v[2] & m4({h[4], v[3]}, se, sc, sf, sb), d1b = v[2] & m4({h[4], v[3]}, sb, sf, sc, se);
wire e1a = h[3] & m4({v[3], h[4]}, sc, se, sb, sf), e1b = h[3] & m4({v[3], h[4]}, sf, sb, se, sc);
wire a1a = a_on & m4(h[4:3], sd, sG, sG, sa), a1b = a_on & m4(h[4:3], sa, sG, sG, sd);
reg  sdot;
always @* case (area)
	0, 1:    sdot = b1a | e1a;
	2, 4:    sdot = d1b | a1b;
	3, 5:    sdot = d1a | a1a;
	default: sdot = b1b | e1b;
endcase
wire [7:0] score = sdot & swin ? 8'd1 << who : 8'd0;

wire       grid = h[4] & h[3] & v[3] & v[2];
reg  [7:0] mask;                                                 // the eight video outputs
always @* begin
	mask = car | score | {5'd0, rt, 2'd0};
	case (test) 0: ; 1: mask = {5'd0, grid, 2'd0}; 2: mask = 8'h04; 3: mask = 0; endcase
	if (reset) mask = 0;
end

`ifdef SIM
assign dbg_ce = ce;
assign dbg_a  = {crk, |score, rt, th, flash, ~over, play, ~cr, ~s_rst, vres, 1'b0, ~car};
assign dbg_chk = {chk[7], chk[6], chk[5], chk[4], chk[3], chk[2], chk[1], chk[0]};
assign dbg_ten = {ten[7], ten[6], ten[5], ten[4], ten[3], ten[2], ten[1], ten[0]};
assign dbg_b  = {~crash, ~skid, paid, clr, quiet};
`endif

//////////////////////////// picture: 652 clocks (448 to 1023, 116 to 191), lines 24 to 263

// a line of the picture ends at 191, after the line counter has moved on: lines are counted from 192
reg        va = 0;
reg  [4:0] vcnt = 31;                                            // lines since the picture ended
wire       hact = h[9] | (&h[8:6]) | (~h[8] & (h[7:6] != 3));
wire       act  = hact & va;
wire       newline = h == 10'd192;

// Flip Screen (added): the frame is kept and shown backwards. Every other frame is written from the end to the start, so
// each cell is read, and then written with the new frame, at the same place: one memory is enough and nothing tears
localparam [17:0] LAST = 18'd156479;
(* ramstyle = "M10K" *) reg [7:0] fb[0:LAST];
reg  [17:0] fa = 0;
reg         back = 0;
reg   [7:0] fq;
always @(posedge clk) begin
`ifdef FASTSIM
	if (act) fb[fa] <= mask;
`else
	if (ph == 0) fq <= fb[fa];
	else if (ph == 2 && act) fb[fa] <= mask;
`endif
end
always @(posedge clk) if (ce) begin
	if (act) fa <= back ? fa - 1'd1 : fa + 1'd1;
	if (newline) begin
		va   <= v >= 24 || v == 0;                                   // line 263 is a second line 0
		vcnt <= v == 9'd1 ? 5'd0 : &vcnt ? vcnt : vcnt + 1'd1;
		if (v == 9'd1) begin back <= ~back; fa <= back ? 18'd0 : LAST; end
	end
end

// sync, 64 clocks and 3 lines. A step of the positions is 4 clocks or 1 line, taken at one fixed point of the frame
reg [9:0] hs_at = 10'd256;
reg [4:0] vs_at = 5'd8;
reg       hs1 = 0, vs1 = 0;
always @(posedge clk) if (ce) begin
	if (v == 200 && h == 10'd120) begin
		hs_at <= 10'd256 - {{4{hpos[3]}}, hpos, 2'd0};
		vs_at <= 5'd8 - {vpos[3], vpos};
	end
	hs1 <= h >= hs_at && h < hs_at + 10'd64;
	if (h == hs_at) vs1 <= vcnt >= vs_at && vcnt < vs_at + 5'd3;
end

function [23:0] colour(input [7:0] m);                           // current sinks of the colour board, 255 = 2.2K
	reg [9:0] r, g, b;
	begin
		r = (m[1] ? 10'd255 : 10'd0) + (m[2] ? 10'd234 : 10'd0) + (m[5] ? 10'd255 : 10'd0) + (m[6] ? 10'd255 : 10'd0) + (m[7] ? 10'd255 : 10'd0);
		g = (m[2] ? 10'd234 : 10'd0) + (m[3] ? 10'd234 : 10'd0) + (m[4] ? 10'd255 : 10'd0) + (m[5] ? 10'd234 : 10'd0) + (m[6] ? 10'd208 : 10'd0);
		b = (m[0] ? 10'd255 : 10'd0) + (m[2] ? 10'd234 : 10'd0) + (m[3] ? 10'd255 : 10'd0) + (m[6] ? 10'd170 : 10'd0) + (m[7] ? 10'd255 : 10'd0);
		colour = {|r[9:8] ? 8'd255 : r[7:0], |g[9:8] ? 8'd255 : g[7:0], |b[9:8] ? 8'd255 : b[7:0]};
	end
endfunction

reg [7:0] m1, f1;
reg       a1 = 0, h1 = 1, v1 = 1;
always @(posedge clk) if (ce) begin
	m1     <= mask;
`ifdef FASTSIM
	f1     <= fb[fa];
`else
	f1     <= fq;
`endif
	a1     <= act;
	h1     <= ~hact;
	v1     <= ~va;
	rgb    <= a1 ? colour(flip ? f1 : m1) : 24'd0;
	hblank <= h1;
	vblank <= v1;
	hsync  <= hs1;
	vsync  <= vs1;
end
endmodule
