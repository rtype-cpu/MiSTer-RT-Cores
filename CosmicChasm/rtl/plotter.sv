//============================================================================
//  Cosmic Chasm: from the refresh processor's lines to a raster picture
//
//  The counters and accumulators of the board (sheet 5) step along every line.
//  Each point goes into a picture of 512 x 240: two steps of X to a pixel, 3.2
//  steps of Y to a scan line, which is the full 1024 x 768 of the monitor. Where
//  lines cross, the brighter value of each colour stays. Two pictures: one is
//  shown, one is drawn. They change places while the beam is outside the picture.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module plotter
(
	input             clk,
	input             reset,
	input             smooth,         // spread a point over two scan lines

	input      [15:0] w,
	input             w_we,

	input             vblank_start,   // one clock
	input       [8:0] sx,             // pixel to show
	input       [7:0] sy,
	output      [9:0] sq,             // RRRGGGGBBB, two clocks later

	// for the simulation: every line, before it is drawn
	output reg        l_start,
	output reg        l_end,
	output reg        f_end
);

// ------------------------------------------------------------ instruction words
reg  [12:0] wp, rp;
wire [15:0] fq;
wire        empty = wp == rp;
sdpram #(13, 16) fifo (.clk(clk), .wa(wp), .d(w), .we(w_we), .ra(rp), .q(fq));
always @(posedge clk) if (reset) wp <= 0; else if (w_we) wp <= wp + 1'd1;

// ------------------------------------------------------------ line counters
reg [11:0] x /*verilator public*/, y /*verilator public*/;
reg [11:0] rx, ry;
reg [10:0] ax, ay;
reg [11:0] len /*verilator public*/;
reg [11:0] col /*verilator public*/;
wire [11:0] nax = {1'b0, ax} + {1'b0, rx[10:0]};
wire [11:0] nay = {1'b0, ay} + {1'b0, ry[10:0]};
wire step_x = nax[11] ^ rx[11];       // up on a carry; with a negative rate down on no carry
wire step_y = nay[11] ^ ry[11];

wire x_ok = x[11] == x[10] && x[10] == x[9];
wire y_ok = y[11] == y[10] && y[10] == y[9];
// y -384 .. 383 in range: 0 .. 767, times 5/16
wire [9:0]  yo   = y[9:0] + 10'd384;
wire [12:0] y5   = {1'b0, yo, 2'b00} + {3'b000, yo};
wire        y_in = y_ok && yo < 10'd768;
wire [7:0]  line = y5[11:4];
wire [3:0]  frac = y5[3:0];
wire [8:0]  px   = ~x[9:1] ^ 9'h100;    // 511 - x, over two

// ------------------------------------------------------------ control
localparam CLEAR = 0, GET = 1, WAITQ = 2, EXEC = 3, RD = 4, WR = 5, SWAP = 6;
reg  [2:0] st;
reg [15:0] clr;
reg        show;                      // the picture on the screen
reg        pend;

always @(posedge clk) begin
	l_start <= 0; l_end <= 0; f_end <= 0;
	case (st)
	CLEAR: begin
		clr <= clr + 1'd1;
		if (clr == 16'd61439) st <= GET;
	end
	GET: if (~empty) st <= WAITQ;
	WAITQ: begin st <= EXEC; rp <= rp + 1'd1; end
	EXEC: begin
		st <= GET;
		case (fq[14:12])
		0: begin st <= SWAP; f_end <= 1; end
		2: col <= ~fq[11:0];
		3: ry <= fq[11:0];
		4: begin y <= fq[11:0]; ay <= 0; end
		5: rx <= fq[11:0];
		6: begin x <= fq[11:0]; ax <= 0; end
		7: begin len <= fq[11:0]; st <= RD; l_start <= 1; end
		default: ;
		endcase
	end
	RD: st <= WR;
	WR: begin
		if (len == 0) begin st <= GET; l_end <= 1; end
		else begin
			len <= len - 1'd1; st <= RD;
			ax <= nax[10:0]; ay <= nay[10:0];
			if (step_x) x <= rx[11] ? x - 1'd1 : x + 1'd1;
			if (step_y) y <= ry[11] ? y - 1'd1 : y + 1'd1;
		end
	end
	SWAP: if (vblank_start) begin show <= ~show; st <= CLEAR; clr <= 0; end
	default: st <= CLEAR;
	endcase
	if (reset) begin
		st <= CLEAR; clr <= 0; rp <= 0; show <= 0; col <= 0; rx <= 0; ry <= 0; ax <= 0; ay <= 0; x <= 0; y <= 0; len <= 0;
	end
end

// ------------------------------------------------------------ colour of a point
// how much of a point falls on its line and on the nearer neighbour
wire       up   = ~frac[3];
wire [7:0] line2 = up ? line - 1'd1 : line + 1'd1;
wire       l2_ok = up ? line != 0 : line != 8'd239;
wire [2:0] off_mid = up ? ~frac[2:0] : frac[2:0];       // 7: at the edge, 0: in the middle
wire [2:0] part = off_mid[2:1] == 2'b11 ? 3'd4 : off_mid[2] ? 3'd2 : 3'd0;    // of 8

function [9:0] dim(input [11:0] c, input [2:0] p);   // colour times p/8
	reg [6:0] r, g, b;
	begin
		r = c[11:8] * p; g = c[7:4] * p; b = c[3:0] * p;
		dim = {r[6:4], g[6:3], b[6:4]};
	end
endfunction
wire [9:0] c1 = {col[11:9], col[7:4], col[3:1]};
wire [9:0] c2 = (smooth & l2_ok) ? dim(col, part) : 10'd0;

function [9:0] brighter(input [9:0] a, input [9:0] b);
	brighter = {a[9:7] > b[9:7] ? a[9:7] : b[9:7], a[6:3] > b[6:3] ? a[6:3] : b[6:3], a[2:0] > b[2:0] ? a[2:0] : b[2:0]};
endfunction

// ------------------------------------------------------------ two pictures, each in even and odd lines
wire        plot  = st == WR && x_ok && y_in;
wire [15:0] a_e   = {(line[0] ? line2[7:1] : line[7:1]), px};
wire [15:0] a_o   = {(line[0] ? line[7:1] : line2[7:1]), px};
wire [9:0]  c_e   = line[0] ? c2 : c1;
wire [9:0]  c_o   = line[0] ? c1 : c2;
wire [15:0] s_a   = {sy[7:1], sx};
reg         s_odd, show_q;
wire [9:0]  q[0:1][0:1];

genvar p, o;
generate for (p = 0; p < 2; p = p + 1) begin : page
	for (o = 0; o < 2; o = o + 1) begin : half
		wire        mine = show != p;                  // being drawn
		wire [15:0] da   = o ? a_o : a_e;
		wire [15:0] wa   = st == CLEAR ? clr : da;
		wire [9:0]  wd   = st == CLEAR ? 10'd0 : brighter(q[p][o], o ? c_o : c_e);
		wire        in   = wa[15:9] < 7'd120;
		sdpram #(16, 10, 61440) mem
		(
			.clk(clk), .wa(wa), .d(wd), .we(mine & in & (st == CLEAR | plot)),
			.ra(mine ? da : s_a), .q(q[p][o])
		);
	end
end endgenerate
always @(posedge clk) begin s_odd <= sy[0]; show_q <= show; end
assign sq = q[show_q][s_odd];
endmodule
