//============================================================================
//  From a moving beam to a 15 kHz raster picture of 640 x 240 dots
//
//  Two pictures in block RAM. One is shown and wiped behind the raster, the
//  other takes the lines. They change places at the start of vertical blank.
//  A dot is 4 bits of colour and 6 bits of brightness; the brighter one stays.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module picture #(parameter FAST = 0)
(
	input             clk,          // 48.384 MHz, four clocks for a dot

	// beam: x is the long side of the picture, y the short one, 2^20 is one unit
	input             beam,
	input signed [31:0] x, y,
	input       [3:0] color,        // red, blue, two bits of green: 1 is on
	input       [3:0] z,
	input             flip,
	input             softer,         // share a line between two raster lines
	output reg        start, stop,  // a pass of the list, once for each picture

	input signed [3:0] h_adj, v_adj,
	output reg        ce_pix,
	output reg  [7:0] r, g, b,
	output reg        hblank, vblank, hsync, vsync,
	output     [20:0] place         // where the raster is
);

//////////////////   raster   //////////////////

localparam [9:0] HT = 770;          // 15.709 kHz
localparam [8:0] VT = 262;          // 59.96 Hz

reg [1:0] ph = 0;
reg [9:0] h = 0;
reg [8:0] v = 0;
assign    place = {v, h, ph};
reg       front = 0;                // the picture that is shown
reg       turn = 0;                 // half a turn: it is read (and wiped) from the other end
wire [9:0] hh = turn ? 10'd639 - h : h;
wire [7:0] vv = turn ? 8'd239 - v[7:0] : v[7:0];

always @(posedge clk) begin
	ph    <= ph + 1'd1;
	start <= 0; stop <= 0;
	if (ph == 3) begin
		h <= h + 1'd1;
		if (h == HT - 1) begin
			h <= 0;
			v <= (v == VT - 1) ? 9'd0 : v + 1'd1;
		end
		if (h == 0  && v == 60)  start <= 1;    // late, so that the picture shows fresh positions
		if (h == 0  && v == 240) stop  <= 1;    // 46 ms of the board's time later
		if (h == 32 && v == 240) begin front <= ~front; turn <= flip; end
	end
end

//////////////////   where the beam is   //////////////////

// 858 units are 640 dots, 552 units are 240 raster lines; the self test's grid is 847 x 548
localparam signed [17:0] KX = 18'sd97768;       // 640/858 * 2^17
localparam signed [17:0] KY = 18'sd56987;       // 240/552 * 2^17

reg  signed [22:0] sx, sy;          // 11 bits after the point
reg  signed [40:0] mx, my;          // 28 bits after the point
reg                v1, v2, v3;
reg          [7:0] c1, c2, c3;
reg          [9:0] col;
reg          [7:0] row;
reg          [3:0] frac;
wire signed [12:0] colw = $signed(mx[40:28]) + 13'sd320;
wire signed [12:0] roww = $signed(my[40:28]) + 13'sd120;

always @(posedge clk) begin
	v1 <= beam && z != 0 && color != 0;
	c1 <= {color, z};
	sx <= x[31:9];
	sy <= y[31:9];
	v2 <= v1; c2 <= c1;
	mx <= sx * KX;
	my <= sy * KY;
	v3 <= v2 && colw >= 0 && colw < 640 && roww >= 0 && roww < 240;
	c3 <= c2; col <= colw[9:0]; row <= roww[7:0]; frac <= my[27:24];
end

// The spot is two dots wide. Its brightness goes to the nearest raster line, or is shared with the next one
reg        v4;
reg  [3:0] pc4;
reg  [5:0] lev_a, lev_b;
reg  [9:0] col4;
reg  [7:0] row4, row4b;
reg        two;

// frac 0..15 inside a raster line; its middle is 8
wire       up   = ~frac[3];                     // the neighbour is the line above
wire [3:0] off_mid = frac[3] ? frac - 4'd8 : 4'd8 - frac;      // 0..8 from the middle
reg  [4:0] wn, wf;
always @*
	case (off_mid)
		0, 1, 2: begin wn = 16; wf = 0;  end
		3:       begin wn = 16; wf = 2;  end
		4:       begin wn = 15; wf = 5;  end
		5:       begin wn = 14; wf = 7;  end
		6:       begin wn = 12; wf = 9;  end
		7:       begin wn = 11; wf = 10; end
		default: begin wn = 10; wf = 10; end
	endcase
wire [10:0] pn = {c3[3:0], c3[3:2]} * wn;
wire [10:0] pf = {c3[3:0], c3[3:2]} * wf;

always @(posedge clk) begin
	v4    <= v3;
	pc4   <= c3[7:4];
	col4  <= col;
	row4  <= row;
	row4b <= up ? row - 1'd1 : row + 1'd1;
	two   <= softer && wf != 0 && (up ? row != 0 : row != 239);
	lev_a <= softer ? pn[9:4] : {c3[3:0], c3[3:2]};
	lev_b <= pf[9:4];
end

//////////////////   four banks: even and odd lines, even and odd dots   //////////////////

function [15:0] address(input [7:0] rr, input [9:0] cc);
	address = {1'b0, rr[7:1], 8'd0} + {3'b0, rr[7:1], 6'd0} + cc[9:1];
endfunction

wire [9:0] col4n = col4 + 1'd1;

reg         wipe;
reg  [15:0] show_a;
wire  [9:0] show_q[4];
reg   [1:0] show_b;

genvar i;
generate if (!FAST) for (i = 0; i < 4; i = i + 1) begin : bank
	// the raster line and dot of this bank that the beam touches
	wire       rs = i[1] == row4[0];
	wire [7:0] rr = rs ? row4 : row4b;
	wire [9:0] cc = (i[0] == col4[0]) ? col4 : col4n;

	reg        e5, e6, e7, e8, w9, w10, w11, w12;
	reg [15:0] a5, a6, a7, a8, a9, a10, a11, a12;
	reg  [9:0] d5, d6, d7, d8, d9, d10, d11, d12;
	wire [9:0] qa, qb;

	// what the dot holds; the last four writes haven't reached the RAM when it is read
	wire [9:0] qx  = front ? qa : qb;               // drawn: the picture that isn't shown
	wire [9:0] old = (w9  && a9  == a8) ? d9  : (w10 && a10 == a8) ? d10 :
	                 (w11 && a11 == a8) ? d11 : (w12 && a12 == a8) ? d12 : qx;

	// the write port also wipes the picture that is shown
	reg        wa, wb;
	reg [15:0] aa, ab, ra, rb;
	reg  [9:0] da, db;

	always @(posedge clk) begin
		e5 <= v4 && (rs | two) && cc < 640;
		a5 <= address(rr, cc);
		d5 <= {pc4, rs ? lev_a : lev_b};
		e6 <= e5; a6 <= a5; d6 <= d5;               // ra, rb
		e7 <= e6; a7 <= a6; d7 <= d6;               // the RAM reads
		e8 <= e7; a8 <= a7; d8 <= d7;               // and has an output register
		w9 <= e8 && d8[5:0] >= old[5:0]; a9 <= a8; d9 <= d8;
		w10 <= w9;  a10 <= a9;  d10 <= d9;
		w11 <= w10; a11 <= a10; d11 <= d10;
		w12 <= w11; a12 <= a11; d12 <= d11;
	end

	wire wiping = wipe && show_b == i;
	always @(posedge clk) begin
		ra <= front ? a5 : show_a;
		rb <= front ? show_a : a5;
		wa <= front ? w9 : wiping;  aa <= front ? a9 : show_a;  da <= front ? d9 : 10'd0;
		wb <= front ? wiping : w9;  ab <= front ? show_a : a9;  db <= front ? 10'd0 : d9;
	end
	pictram pic_a(.clk(clk), .waddr(aa), .din(da), .we(wa), .raddr(ra), .dout(qa));
	pictram pic_b(.clk(clk), .waddr(ab), .din(db), .we(wb), .raddr(rb), .dout(qb));
	assign show_q[i] = front ? qb : qa;
end else begin : nobank for (i = 0; i < 4; i = i + 1) begin : z assign show_q[i] = 0; end end endgenerate

//////////////////   to the monitor   //////////////////

// dot h of the raster is fetched while h is counted, shown three dots later
// A new position is taken over in the middle of the picture only, so that no sync is cut
reg signed [3:0] ha = 0, va = 0;
always @(posedge clk) if (h == 0 && v == 120) begin ha <= h_adj; va <= v_adj; end
wire signed [10:0] hsa = 11'sd661 + ha;
wire signed  [9:0] vsa = 10'sd244 + (va < -4'sd4 ? -4'sd4 : va);

reg [9:0] h1, h2; reg [8:0] vv1; reg [9:0] dot;
reg       act1;
wire      act2 = h2 < 640;
wire [5:0] lv = dot[5:0];
// 6 bits to 8, three levels of green
wire [7:0] l8 = {lv, lv[5:4]};
wire [9:0] l3 = l8 * 2'd3;
always @(posedge clk) begin
	wipe   <= 0;
	ce_pix <= 0;
	if (ph == 3) begin
		show_a <= address(vv, hh);
		show_b <= {vv[0], hh[0]};
		act1   <= h < 640 && v < 240;
		h1     <= h; vv1 <= v;
		// result of the dot before
		dot    <= act1 ? show_q[show_b] : 10'd0;
		h2     <= h1;
	end
	if (ph == 2) wipe <= act1;                      // after its read
	if (ph == 2) ce_pix <= 1;                       // the dot stands since two clocks and stays for two more
	if (ph == 0) begin
		r <= dot[9] ? l8 : 8'd0;
		b <= dot[8] ? l8 : 8'd0;
		case (dot[7:6])
			3: g <= l8;
			2: g <= l3[9:2] - l3[9:5];              // two thirds
			1: g <= {2'b0, l8[7:2]} + {4'b0, l8[7:4]};   // one third
			0: g <= 0;
		endcase
		hblank <= ~act2;
		vblank <= ~(vv1 < 240);
		hsync  <= $signed({1'b0, h2}) >= hsa && $signed({1'b0, h2}) < hsa + 57;
		if ($signed({1'b0, h2}) == hsa) vsync <= $signed({1'b0, vv1}) >= vsa && $signed({1'b0, vv1}) < vsa + 3;
	end
end
endmodule
