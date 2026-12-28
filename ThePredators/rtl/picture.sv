//============================================================================
//  The Predators: line drawer and clear of one station
//
//  The board has two pages of 512 x 256 x 4 bits for each station. Here every
//  station keeps the columns 326-435, the panel at the top of the turned screen,
//  where the game draws only what changes; the columns 48-325, drawn anew for
//  each picture, exist once, for the station that is shown.
//
//  Two 7497 rate multipliers step X and Y: with the six bits of the sine and
//  cosine PROM, bit 5 passes every second clock, bit 4 every fourth, and so on.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module picture
(
	input             clk,
	input             rst,

	input             o_line,
	input             o_clear,
	input             o_page,
	input      [16:0] o_x, o_y,     // 256 = first column, first line
	input      [19:0] o_vec,        // {colour, angle, length}
	input       [8:0] o_first, o_last,
	input      [15:0] clip,         // {min, max} in units of two pixels
	output            active,

	input             pr_we,        // sine and cosine PROM
	input       [8:0] pr_a,
	input       [7:0] pr_d,

	output reg        f_we,         // lower part
	output reg [16:0] f_a,
	output reg  [3:0] f_d,

	input      [15:0] rd_a,         // panel: {page, line, column}
	output      [3:0] rd_q
);

reg         line, clear;
reg   [2:0] pre;
reg  [17:0] x, y;
reg   [7:0] n, len;
reg   [3:0] col;
reg   [7:0] angle;
reg   [7:0] vx, vy;
reg         page;
reg   [8:0] cx, first, last;
reg   [7:0] cy;
assign active = line | clear;

// PROM: 0-FF X, 100-1FF Y
reg  [7:0] prom[0:511];
reg  [8:0] pa;
reg  [7:0] pq;
always @(posedge clk) begin
	if (pr_we) prom[pr_a] <= pr_d;
	pq <= prom[pa];
end

function step(input [7:0] c, input [5:0] m);
	casez (c[5:0])
		6'b?????0: step = m[5];
		6'b????01: step = m[4];
		6'b???011: step = m[3];
		6'b??0111: step = m[2];
		6'b?01111: step = m[1];
		6'b011111: step = m[0];
		default:   step = 0;
	endcase
endfunction

wire [17:0] px = x - 18'd256, py = y - 18'd256;
wire in_win = px[17:9] == 0 && py[17:8] == 0 && px[8:1] >= clip[15:8] && px[8:1] <= clip[7:0];

reg [17:0] wa; reg [3:0] wd; reg we;
wire       mid  = wa[8:0] < 9'd326;
wire       vis  = wa[16:9] >= 8'd20 && wa[16:9] < 8'd252;
wire [8:0] side = wa[8:0] - 9'd326;
reg        h_we; reg [15:0] h_a; reg [3:0] h_d;
reg        m_we, m_page; reg [15:0] m_y; reg [8:0] m_x; reg [3:0] m_d;
always @(posedge clk) begin
	h_we <= we & ~mid & vis & (wa[8:0] < 9'd436);
	h_a  <= {wa[17:9], side[6:0]}; h_d <= wd;
	m_we <= we & mid & vis & (wa[8:0] >= 9'd48); m_page <= wa[17]; m_d <= wd;
	m_y  <= (wa[16:9] - 8'd20) * 9'd278; m_x <= wa[8:0] - 9'd48;
	f_we <= m_we; f_a <= {m_page, m_y + {7'd0, m_x}}; f_d <= m_d;
end
dpram #(16, 4) panel (.clk(clk), .a_addr(h_a), .a_din(h_d), .a_we(h_we), .a_dout(), .b_addr(rd_a), .b_dout(rd_q));

always @(posedge clk) begin
	we <= 0;
	if (o_line) begin
		line <= 1; pre <= 0; page <= o_page;
		x <= {o_x[16], o_x}; y <= {o_y[16], o_y};
		{col, angle, len} <= o_vec; n <= 0;
	end
	else if (line) begin
		// four clocks to look up the angle, then two for each pixel
		if (pre < 3'd4) begin
			pre <= pre + 1'd1;
			case (pre)
				0: pa <= {1'b0, angle};
				1: pa <= {1'b1, angle};
				2: vx <= pq;
				3: vy <= pq;
				default: ;
			endcase
		end
		else if (n == len) line <= 0;
		else if (pre == 3'd4) begin
			we <= in_win; wa <= {page, py[7:0], px[8:0]}; wd <= col;
			pre <= 3'd5;
		end
		else begin
			if (step(n, vx[5:0])) x <= vx[7] ? x - 1'd1 : x + 1'd1;
			if (step(n, vy[5:0])) y <= vy[7] ? y - 1'd1 : y + 1'd1;
			n <= n + 1'd1; pre <= 3'd4;
		end
	end
	if (o_clear) begin
		clear <= 1; page <= o_page; first <= o_first; last <= o_last; cx <= o_first; cy <= 0;
	end
	else if (clear) begin
		we <= 1; wa <= {page, cy, cx}; wd <= 0;
		cx <= cx + 1'd1;
		if (cx == last) begin
			cx <= first; cy <= cy + 1'd1;
			if (&cy) clear <= 0;
		end
	end
	if (rst) begin line <= 0; clear <= 0; we <= 0; end
end

endmodule
