//============================================================================
//  Super Speed Race: picture of the game logic board (A084-90704-C762)
//
//  Follows the schematic of the Midway manual, page 23. There is no video
//  memory: the scenery, the six other cars and the player's car come straight
//  from three ROMs through counters that the program loads in every blank.
//
//  One pixel is 8 clocks. The sync chain steps at phase 0, the position
//  counters a quarter of a pixel later ("CLOCK 2").
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Positions count only when they are written in the blank, because the latches are held clear
// outside it in the schematics; this differs from MAME.
module video
(
	input             clk,
	input       [2:0] phase,
	input             as_mame,        // for the comparison only: draw as MAME 0.276 does
	input             restart,        // for the comparison only
	input             run,            // 0 in a pause

	input             io_wr,          // one clock, ports 10-1F
	input       [3:0] io_addr,
	input       [7:0] io_data,

	output reg        vblank,         // "VBLNK"
	output reg  [8:0] h,              // 038-1FF, 456 pixels
	output reg  [8:0] v,              // 0F8-1FF, 264 lines
	output reg        line_start,     // one clock: h is 038
	output reg        pix_ce,         // one clock: pix is the pixel at pix_x, pix_y
	output reg        pix_on,         // inside the visible picture
	output reg  [8:0] pix_x,          // 0-374
	output reg  [7:0] pix_y,          // 0-247
	output reg  [3:0] pix,            // red, green, blue, bright

	output      [9:0] car_addr,  drone_addr,
	output     [10:0] track_addr,
	output            car_a10,   drone_a10,
	input       [7:0] car_data,  drone_data, track_data
);

// ---------------------------------------------------------------- sync chain (A5 B5 B6, A4 B4 C5, E4)

wire step  = (phase == 3'd0);    // 7.15 MHz rises
wire step2 = (phase == 3'd2);    // CLOCK 2 rises

wire      eol_start = step && (h == 9'h1FE);
wire      eol       = (h == 9'h1FF);
wire [8:0] v_next   = (v == 9'h1FF) ? 9'h0F8 : v + 1'd1;
initial begin vblank = 1; h = 9'h038; v = 9'h0F8; end
always @(posedge clk) line_start <= step & eol;

always @(posedge clk) if (step) begin
	h <= eol ? 9'h038 : h + 1'd1;
	if (h == 9'h1FE) begin
		v <= v_next;
		if (v_next == 9'h0F8) vblank <= 1;
		if (v_next == 9'h108) vblank <= 0;
	end
end
// the vertical counters see a clock at the start of the last pixel of a line
wire car_line   = eol_start & ~vblank & run;             // the counters wait during a pause
wire track_line = eol_start & (~vblank | (v_next == 9'h108)) & run;

// ---------------------------------------------------------------- position registers

// the horizontal ones are held cleared outside the blank, which makes the counters start again at 038
reg [8:0] car_h = 9'h038, drone_h = 9'h038, track_h = 9'h038;
reg [4:0] car_pic = 0;
reg [5:0] drone_off = 6'h3F;
reg [2:0] ice = 0;

always @(posedge clk) begin
	if (io_wr) case (io_addr)
		4'h0: car_h[7:0]   <= io_data;
		4'h1: car_pic      <= io_data[4:0];
		4'h2: car_h[8]     <= io_data[0];
		4'h3: drone_h[7:0] <= io_data;
		4'h4: drone_h[8]   <= io_data[0];
		4'h5: drone_off    <= io_data[5:0];
		4'h9: track_h[7:0] <= io_data;
		4'hA: track_h[8]   <= io_data[0];
		4'hB: ice          <= io_data[2:0];
		default: ;
	endcase
	if (~vblank) {car_h, drone_h, track_h} <= {3{9'h038}};
end

// ---------------------------------------------------------------- position counters

reg [8:0] cx = 0, dx = 0, tx = 0;        // car, drones, track
always @(posedge clk) if (step2) begin
	cx <= (vblank || &cx) ? car_h   : cx + 1'd1;
	dx <= (vblank || &dx) ? drone_h : dx + 1'd1;
	tx <= (vblank || &tx) ? track_h : tx + 1'd1;
end

reg [7:0] cy = 0, dy0 = 0, dy1 = 0, dy2 = 0;
always @(posedge clk) begin
	if (car_line) begin
		cy  <= cy  + 1'd1;
		dy0 <= dy0 + 1'd1;
		dy1 <= dy1 + 1'd1;
		dy2 <= dy2 + 1'd1;
	end
	if (io_wr & vblank) case (io_addr)
		4'h6: cy  <= io_data;
		4'hC: dy0 <= io_data;
		4'hD: dy1 <= io_data;
		4'hE: dy2 <= io_data;
		default: ;
	endcase
end

// ---------------------------------------------------------------- player's car (F3)

wire       c_win  = &cx[8:5];
wire       c_line = &cy[7:4];
reg  [7:0] c_reg = 0;
assign car_addr = {car_pic[2:0], cy[3:0], cx[4:2]};
assign car_a10  = car_pic[3];
always @(posedge clk) begin
	if (step && c_win && cx[1:0] == 2'd3) c_reg <= car_data;
	if (!c_line || (!c_win && cx[2])) c_reg <= 0;
end
wire [3:0] c_pix = (vblank | ~car_pic[4]) ? 4'd0 : cx[1] ? c_reg[7:4] : c_reg[3:0];

// ---------------------------------------------------------------- the other cars (J3, N3)

reg toggle = 0, vblank_old = 1;
always @(posedge clk) begin
	vblank_old <= vblank;
	if (vblank & ~vblank_old & run) toggle <= ~toggle;
	if (restart) toggle <= 0;
end

wire [3:0] col = dx[8:5];
wire en0 = &dy0[7:4] & ((col == 4'hF & ~drone_off[0]) | (col == 4'h4 & ~drone_off[1]));
wire en1 = &dy1[7:4] & ((col == 4'h3 & ~drone_off[2]) | (col == 4'h9 & ~drone_off[3]));
wire en2 = &dy2[7:4] & ((col == 4'h7 & ~drone_off[4]) | (col == 4'hC & ~drone_off[5]));
wire d_win = en0 | en1 | en2;
wire [3:0] d_row = ({4{en0}} & dy0[3:0]) | ({4{en1}} & dy1[3:0]) | ({4{en2}} & dy2[3:0]);
reg  [7:0] d_reg = 0;
assign drone_addr = {dx[7:6], dx[5] ^ toggle, d_row, dx[4:2]};
assign drone_a10  = dx[8];
always @(posedge clk) begin
	if (step && d_win && dx[1:0] == 2'd3) d_reg <= drone_data;
	if (!d_win && dx[2]) d_reg <= 0;
end
wire [3:0] d_pix = vblank ? 4'd0 : dx[1] ? d_reg[7:4] : d_reg[3:0];

// ---------------------------------------------------------------- track (L3)

// upper scenery: N5 N6 count down, it ends when bit 7 drops
// lower scenery: M5 M6 count down to 0, then up
reg [7:0] tu = 0, tl = 0;
reg       upper = 1, lower = 0;
always @(posedge clk) begin
	if (track_line) begin
		tu <= tu - 1'd1;
		tl <= lower ? tl + 1'd1 : tl - 1'd1;
	end
	if (io_wr & vblank) case (io_addr)
		4'h7: tu <= {1'b1, io_data[6:0]};
		4'h8: tl <= {1'b1, io_data[6:0]};
		default: ;
	endcase
	if (vblank)      upper <= 1; else if (!tu[7])             upper <= 0;
	if (vblank)      lower <= 0; else if (tl == 8'd0 && !eol) lower <= 1;
end
wire       low_on = as_mame ? (lower & |tl) : lower;    // MAME starts it one line later
wire [4:0] t_row  = upper ? ~tu[4:0] : as_mame ? tl[4:0] - 1'd1 : tl[4:0];
reg  [7:0] t_reg = 0;
assign track_addr = {tx[7:5], t_row, tx[4:2]};
always @(posedge clk) if (step && tx[1:0] == 2'd3) t_reg <= track_data;
wire [3:0] t_pix = tx[1] ? t_reg[7:4] : t_reg[3:0];

// ---------------------------------------------------------------- ice (U1, S1)

// two JK flip-flops with master and slave: the first one marks the rest of the line after the
// track counter started again, the second one is loaded at the line end and turned over at that place
wire wrap = &tx;
wire jk_clk = eol | wrap;
reg  wrap_old = 0, jk_old = 0, passed = 0, ice_m = 0, ice_q = 0;
always @(posedge clk) begin
	wrap_old <= wrap;
	jk_old   <= jk_clk;
	if (eol) passed <= 0; else if (wrap & ~wrap_old) passed <= 1;
	if (jk_clk) begin
		if      (~ice_q & ( ice[0] | passed)) ice_m <= 1;
		else if ( ice_q & (~ice[0] | passed)) ice_m <= 0;
	end
	else if (jk_old) ice_q <= ice_m;
	else ice_m <= ice_q;
	if (~ice[2]) {ice_m, ice_q} <= 0;
end
wire      white = ice_q | ice[1];
reg [3:0] white_late = 0;
always @(posedge clk) if (step2) white_late <= {white_late[2:0], ice_q};
wire      road = as_mame ? (white_late[3] | ice[1]) : white;

// ---------------------------------------------------------------- colour mixer (K1 N1 M1 L1)

// where the player's car touches another car the colours add up; MAME puts the player on top
wire [3:0] cars = as_mame ? (|c_pix ? c_pix : d_pix) : (c_pix | d_pix);
wire [3:0] back = (upper | low_on) ? t_pix : {4{road}};

always @(posedge clk) begin
	pix_ce <= step;
	if (step) begin
		pix    <= |cars ? cars : back;
		pix_x  <= h - 9'h088;
		pix_y  <= v[7:0] - 8'h08;
		pix_on <= ~vblank && (h >= 9'h088) && (h <= 9'h1FE);
	end
end

endmodule
