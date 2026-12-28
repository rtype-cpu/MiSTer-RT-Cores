//============================================================================
//  Indy 800: one of the eight car boards
//
//  Written from the car board drawing (Kee Games / Atari 1975). There is no
//  program: the car is a "slipping counter". A second set of raster counters
//  runs beside the picture's own; when the motion PROM makes one of its lines
//  or fields a little longer or shorter, the car slips across the screen.
//
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module car
(
	input            clk, ce,        // ce: 14.318 MHz, the crystal of the machine
	input            init,           // power on
	input            hold,           // pause: the counters go on so that the picture stays, but nothing moves

	input            clear,          // CAR RESET
	input            attract,        // no game, or no coin for this car
	input            vclock,         // two pulses a line during HSYNC, lines 4 to 255
	input            vreset,         // one line a frame
	input            rt,             // white dot of the track
	input            other,          // another car is drawn here
	input            next,           // the other car of the pair is drawn here

	input            wa, wb,         // steering wheel, two light sensors
	input            gas, brake, horn,

	output           pix,            // the car
	output     [4:0] speed,
	output           skid,
	output           crash,
	output reg       tone,           // horn, 760 Hz

	input            rom_wr, mot_wr,
	input      [8:0] dl_addr,
	input      [7:0] dl_data
`ifdef SIM
	, output [4:0] dbg_rot, output dbg_col
`endif
);


reg [7:0] rom[0:511];                // 003186: 32 directions, 8 lines of 16 dots
reg [7:0] mot[0:31];                 // 003187: slip for every direction
reg [7:0] rom_q, mot_q;

reg [11:0] h = 0;                    // H3 J2 H2
reg  [7:0] v = 0;                    // K3 L3
reg        half = 0;                 // J1
reg  [3:0] fr = 0;                   // B1: frames
reg  [4:0] spd = 0;                  // C2 A1
reg  [7:0] turn = 8'hE1;             // E2 F2: 128 steps for a full circle
reg  [3:0] way = 4'hC;               // D1: direction of travel
assign     speed = spd;
wire [4:0] rot = turn[6:2];

wire vtc  = (&v) & ~half;            // the car's last line: once a frame
wire hwin = &h[11:4];
wire win  = hwin & (&v[7:4]) & ~half;

//////////////////////////// picture

wire [8:0] rom_a = {rot, v[3:1], h[4]};
always @(posedge clk) begin
	if (rom_wr) rom[dl_addr] <= dl_data;
`ifndef FASTSIM
	rom_q <= rom[rom_a];
`endif
end
`ifdef FASTSIM
always @* begin rom_q = rom[rom_a]; mot_q = mot[{dir, rot[0]}]; end
`endif
reg  [7:0] lat = 0;                  // the PROM has an output latch
wire [7:0] dots = h[3] ? rom_q : lat;
reg        px = 0;
assign     pix = px & hwin;
always @(posedge clk) if (ce) begin
	if (h[3]) lat <= rom_q;
	// the gates open the window 100 ns late: dot 0 is lost. Dot 8 comes late out of the PROM and is lost if the line was dark
	px <= win & (h[3:0] != 0) & dots[h[2:0]] & (h[3:0] != 8 | lat[7] | lat[0]);
end

//////////////////////////// movement

wire [3:0] sl = spd[4:1];
wire       go = sl > {fr[0], fr[1], fr[2], fr[3]} && !hold;      // the share of frames in which the car moves
wire       coll;
wire       free = ~((spd[4] | spd[3]) & brake) & ~coll;
assign     skid = ~free;            // braking at speed, or hit by a car: it slides on, and screeches
wire [3:0] dir  = free ? rot[4:1] : way;
always @(posedge clk) begin
	if (mot_wr) mot[dl_addr[4:0]] <= dl_data;
`ifndef FASTSIM
	mot_q <= mot[{dir, rot[0]}];
`endif
end
wire [3:0] dh = go & vreset ? {~mot_q[7], mot_q[6], ~mot_q[5], ~mot_q[4]} : 4'd4;   // 4: a line of 908 clocks
wire [3:0] dv = go ? {mot_q[3], ~mot_q[2], ~mot_q[1], ~mot_q[0]} : 4'd8;            // 8: 504 half lines

reg vck_o = 0;
wire vstep = vclock & ~vck_o;
wire [7:0] vn = vtc ? {4'd0, dv} : v + 8'd1;
always @(posedge clk) if (ce) begin
	vck_o <= vclock;
	h     <= &h ? {8'hC7, dh} : h + 1'd1;
	if (vstep) begin
		v <= vn;
		if (v[7] & ~vn[7]) half <= ~half;
	end
	if (clear | init) begin h <= 1; v <= 0; half <= 0; end           // 1: the way of the clock through the gates
end

//////////////////////////// steering: one step a frame at most

reg  right = 0, step = 0, wa_o = 0, wb_o = 0, up_o = 1, dn_o = 1, half_o = 0;
wire s_n = vtc | (~attract & ~step);
wire act = ~(~(coll & vtc) & s_n);
wire rgt = right | attract;          // in the attract mode all cars spin
wire up  = ~(act & rgt), dn = ~(act & ~rgt);   // the counter takes an edge of one input only while the other is high
// Two 74193 in a row. A change of direction during a step can pass a carry on without a count in the first one; the board does that too
reg  cy_o = 1, by_o = 1;
wire [3:0] lo = turn[3:0] + {3'd0, up & ~up_o & dn} - {3'd0, dn & ~dn_o & up};
wire cy  = up | ~(&lo), by = dn | (|lo);
always @(posedge clk) if (ce) begin
	if (~hold) begin
		wa_o <= wa; wb_o <= wb; up_o <= up; dn_o <= dn;
		if (attract) right <= 1; else if (wb_o & ~wb) right <= ~wa;
		if (vtc) step <= 0; else if (attract | (wa_o & ~wa)) step <= 1;
		turn[3:0] <= lo;
		cy_o <= cy; by_o <= by;
		if (cy & ~cy_o & by) turn[7:4] <= turn[7:4] + 1'd1;
		if (by & ~by_o & cy) turn[7:4] <= turn[7:4] - 1'd1;
		if (free) way <= rot[4:1];
	end
	if (clear | init) begin turn <= 8'hE1; cy_o <= 1; by_o <= 1; end
	if (init) begin right <= 0; step <= 0; up_o <= 1; dn_o <= 1; end
end

//////////////////////////// speed: 0 to 30, looked at every eighth frame

wire look  = vtc & (&fr[2:0]);
wire more  = look & gas & ~brake & fr[3] & ~(&spd[4:1]);
wire less  = look & (~gas | (brake & fr[3]));
reg  more_o = 0, less_o = 0;
wire stop  = attract | crash;
always @(posedge clk) if (ce) begin
	half_o <= half;
	if (~hold) begin
		if (half_o & ~half) fr <= fr + 1'd1;
		more_o <= more; less_o <= less;
		if (more_o & ~more) spd <= spd + 1'd1;
		if (less_o & ~less && spd != 0) spd <= spd - 1'd1;
	end
	if (stop | init) spd <= 0;
	if (init) begin fr <= 0; more_o <= 0; less_o <= 0; end
end

//////////////////////////// crash with the track, collision with a car

reg f1 = 0, f2 = 0, vr_o = 0, rt_o = 0, ot_o = 0, px_o = 0;        // f1: no contact in this frame, f2: none in the frame before
assign crash = f2 & ~f1;
wire   hits  = pix | (px_o & px & ~hwin);         // a dot that the end of the car's window cuts off lasts 12 ns longer, enough for a touch
always @(posedge clk) if (ce) begin
	vr_o <= vreset; rt_o <= rt; ot_o <= other; px_o <= pix;
	if (~hold) begin
		if (vr_o & ~vreset) begin f1 <= 1; f2 <= f1; end
		if (hits & rt_o) f1 <= 0;                                      // taken half a clock after the car's dot begins: the track is still at the dot before
	end
	if (init) begin f1 <= 1; f2 <= 0; end
end

`ifdef MAMETIME
reg woke = 0;
`endif
`ifdef MAMETIME
localparam [22:0] BUMP = 23'd6453547;                            // MAME's clock is 0.06% fast
`else
localparam [22:0] BUMP = 23'd6449652;                            // 555 with 82K and 5 uF: 0.451 s
`endif
// taken at the same moment as the track: the other cars are still at the dot before, but the second car of the pair comes through one gate less
reg [22:0] bump = 0;
reg [20:0] rest = 0;                              // the capacitor empties for a while after a pulse: a second hit within some 0.1 ms has a shorter one
assign coll = bump != 0;
always @(posedge clk) if (ce) begin
	if (~hold) begin
		rest <= bump == 1 ? 21'd1194000 : rest - (rest >> (|rest[20:17] ? 9 : 8)) - (rest >> (|rest[20:11] ? 10 : 9)) - (rest >> (|rest[20:11] ? 11 : 10)) - (rest >> 13) - (rest != 0);
		if (coll) bump <= bump - 1'd1;
		else if (pix & (ot_o | next) & f2) bump <= BUMP - rest;
	end
	if (~f2 | init) bump <= 0;
	if (init) rest <= 0;
`ifdef MAMETIME
	if (init) woke <= 0; else if (f2 & ~woke) begin woke <= 1; bump <= BUMP; end    // MAME's 555 begins with a pulse
`endif
end

`ifdef SIM
assign dbg_rot = rot;
assign dbg_col = coll;
`endif

//////////////////////////// horn: the half line clock / 16 / 5

reg [2:0] five = 0;
reg       v3_o = 0;
always @(posedge clk) if (ce) begin
	v3_o <= v[3];
	if (v3_o & ~v[3]) five <= five == 4 ? 3'd0 : five + 1'd1;
	if (attract) five <= 0;
	tone <= ~(five[2] & horn);
end
endmodule
