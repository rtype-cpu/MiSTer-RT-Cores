//============================================================================
//  The MXC06 sprite chip
//
//  256 entries of four words, copied from the sprite memory when the program
//  asks for it. Works one line ahead into a line buffer with two dots per clock.
//  Later entries are drawn over earlier ones. The rules are those worked out for
//  the chip in MAME (decmxc06.cpp), written new here.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mxc06
(
	input             clk,
	input             reset,

	// 68000
	input      [10:1] cpu_a,
	input      [15:0] cpu_d,
	input       [1:0] we,
	output     [15:0] q,
	input             copy,        // one clock

	input             start,       // one clock, first of the line
	input             run,         // the next line is part of the picture
	input       [7:0] y,           // next line, turned already
	input             bank,        // buffer that is shown
	input             odd,         // picture number

	output            rom_req,
	output     [18:3] rom_addr,
	input             rom_gnt,
	input      [63:0] rom_q,
	input             rom_ok,

	input             ce_pix,      // clears the dot shown
	input             clear,
	input       [7:0] x,           // dot to show, turned already
	output      [3:0] pen,         // two clocks later
	output      [3:0] colour,
	output            busy
);

////////////////////   MEMORIES   ////////////////////

reg  [10:0] cnt = 11'd1024;            // copy, 1024 = done
reg         c_we = 0;
reg   [9:0] c_wa;
reg         c_v = 0;
reg   [9:0] c_ra;
wire [15:0] c_q;
ram16 #(10) ram (.clk(clk), .a_addr(cpu_a), .a_din(cpu_d), .a_we(we), .a_dout(q), .b_addr(cnt[9:0]), .b_dout(c_q));
always @(posedge clk) begin
	if (~cnt[10]) cnt <= cnt + 1'd1;
	c_v <= ~cnt[10]; c_ra <= cnt[9:0];
	if (copy) cnt <= 0;
	if (reset) cnt <= 11'd1024;
end

reg   [7:0] n = 0;                     // entry
wire [15:0] w0, w1, w2;
ram1 #(8, 16) buf0 (.clk(clk), .we(c_v & (c_ra[1:0] == 0)), .waddr(c_ra[9:2]), .din(c_q), .addr(n), .dout(w0));
ram1 #(8, 16) buf1 (.clk(clk), .we(c_v & (c_ra[1:0] == 1)), .waddr(c_ra[9:2]), .din(c_q), .addr(n), .dout(w1));
ram1 #(8, 16) buf2 (.clk(clk), .we(c_v & (c_ra[1:0] == 2)), .waddr(c_ra[9:2]), .din(c_q), .addr(n), .dout(w2));

////////////////////   SEARCH   ////////////////////

localparam [2:0] S_IDLE = 0, S_READ = 1, S_LOOK = 2, S_TEST = 3, S_NEXT = 4;
reg   [2:0] st = S_IDLE;
reg   [2:0] left = 0;                  // columns to go after this one
reg         on = 0, in_line = 0, fx, fy;
reg   [3:0] col;
reg   [1:0] h;
reg   [8:0] px;
reg   [6:0] row;
reg  [12:0] code;

wire  [6:0] hm = (7'd16 << w0[12:11]) - 7'd1;               // height - 1
wire  [8:0] rel = {1'b0, y} + 9'd272 + w0[8:0] + {2'd0, hm[6:4], 4'd0};       // y - (240 - sy) + ...
wire        hit = (rel[8:7] == 0) && (rel[6:0] <= hm);
wire        shown = ~px[8] | (px > 9'd496);

// requests on their way, at most four
reg   [1:0] q_in = 0, q_rom = 0, q_out = 0;
reg   [2:0] q_n = 0;
reg   [3:0] q_have = 0;
reg   [8:0] q_x[0:3];
reg   [3:0] q_c[0:3];
reg         q_f[0:3];
reg  [63:0] q_d[0:3];
reg         rq = 0;
reg  [15:0] ra;
assign rom_req  = rq;
assign rom_addr = ra;
wire        push = (st == S_TEST) & on & in_line & shown & ~rq & ~q_n[2];
wire        stay = (st == S_TEST) & on & in_line & shown & ~push;
wire        pop;

wire [12:0] tile = (code & ~{10'd0, h == 2'd3, h[1], h != 0}) | {10'd0, row[6:4]};

always @(posedge clk) begin
	case (st)
		S_READ: st <= S_LOOK;
		S_LOOK: begin
			if (left == 0) begin
				on <= w0[15] & (~w2[11] | odd);
				in_line <= hit;
				{fy, fx, h} <= w0[14:11];
				col  <= w2[15:12];
				px   <= 9'd240 - w2[8:0];
				row  <= w0[14] ? hm - rel[6:0] : rel[6:0];
				left <= w0[15] ? 3'((4'd1 << w0[10:9]) - 4'd1) : 3'd0;
			end
			else begin px <= px - 9'd16; left <= left - 1'd1; end
			code <= w1[12:0];
			st <= S_TEST;
			n <= n + 1'd1;
		end
		S_TEST: if (~stay) st <= (n == 0) ? S_IDLE : S_LOOK;
		default: ;
	endcase
	if (push) begin
		rq <= 1; ra <= {tile[11:0], row[3:0]};
		q_x[q_in] <= px; q_c[q_in] <= col; q_f[q_in] <= fx; q_have[q_in] <= 0;
		q_in <= q_in + 1'd1;
	end
	if (rom_gnt) rq <= 0;
	if (rom_ok) begin q_d[q_rom] <= rom_q; q_have[q_rom] <= 1; q_rom <= q_rom + 1'd1; end
	if (pop) begin q_have[q_out] <= 0; q_out <= q_out + 1'd1; end
	q_n <= q_n + {2'd0, push} - {2'd0, pop};
	if (start) begin
		st <= run ? S_READ : S_IDLE; n <= 0; left <= 0; on <= 0;
	end
	if (reset) begin st <= S_IDLE; rq <= 0; q_in <= 0; q_rom <= 0; q_out <= 0; q_n <= 0; q_have <= 0; end
end

////////////////////   DRAW   ////////////////////

reg         dr = 0;
reg   [3:0] step = 0;
reg   [8:0] dx;
reg   [3:0] dc;
reg  [63:0] dd;                        // dot 0 in the lowest bits
wire        last = dr & (step == (dx[0] ? 4'd8 : 4'd7));
assign pop = (~dr | last) & q_have[q_out];
function [63:0] sort(input [63:0] s, input turn);
	reg [3:0] m;
	for (int i = 0; i < 16; i++) begin
		m = turn ? ~i[3:0] : i[3:0];
		sort[4 * i +: 4] = {s[{2'd3, m[3], ~m[2:0]}], s[{2'd2, m[3], ~m[2:0]}], s[{2'd1, m[3], ~m[2:0]}], s[{2'd0, m[3], ~m[2:0]}]};
	end
endfunction
always @(posedge clk) begin
	if (dr) begin step <= step + 1'd1; if (last) dr <= 0; end
	if (pop) begin dr <= 1; step <= 0; dx <= q_x[q_out]; dc <= q_c[q_out]; dd <= sort(q_d[q_out], q_f[q_out]); end
	if (reset) dr <= 0;
end
wire  [7:0] pair = dx[8:1] + {4'd0, step};
wire  [4:0] de = {step, 1'b0} - {4'd0, dx[0]}, dn = de + 5'd1;  // dots for the even and the odd place
wire  [3:0] pe = dd[{de[3:0], 2'd0} +: 4], po = dd[{dn[3:0], 2'd0} +: 4];
wire        we_e = dr & ~pair[7] & ~de[4] & (pe != 0);
wire        we_o = dr & ~pair[7] & ~dn[4] & (po != 0);

wire  [7:0] g0, g1;
reg   [7:0] g;
reg         x0;
wire        cl = ce_pix & clear;
// The line that is shown is cleared, the other one is drawn, so each memory needs one write port.
wire  [7:0] e0, e1, o0, o1;
wire  [6:0] wa0 = bank ? pair[6:0] : x[7:1], wa1 = bank ? x[7:1] : pair[6:0];
wire        ce = cl & ~x[0], co = cl & x[0];
ram1 #(7, 8) line_e0 (.clk(clk), .we(bank ? we_e : ce), .waddr(wa0), .din(bank ? {dc, pe} : 8'd0), .addr(x[7:1]), .dout(e0));
ram1 #(7, 8) line_o0 (.clk(clk), .we(bank ? we_o : co), .waddr(wa0), .din(bank ? {dc, po} : 8'd0), .addr(x[7:1]), .dout(o0));
ram1 #(7, 8) line_e1 (.clk(clk), .we(bank ? ce : we_e), .waddr(wa1), .din(bank ? 8'd0 : {dc, pe}), .addr(x[7:1]), .dout(e1));
ram1 #(7, 8) line_o1 (.clk(clk), .we(bank ? co : we_o), .waddr(wa1), .din(bank ? 8'd0 : {dc, po}), .addr(x[7:1]), .dout(o1));
reg         b0;
always @(posedge clk) b0 <= bank;
assign g0 = b0 ? e1 : e0;
assign g1 = b0 ? o1 : o0;
always @(posedge clk) x0 <= x[0];
assign {colour, pen} = x0 ? g1 : g0;

assign busy = (st != S_IDLE) | (q_n != 0) | dr;

endmodule
