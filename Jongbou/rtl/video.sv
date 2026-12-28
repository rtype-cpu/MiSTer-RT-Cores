//============================================================================
//  Jongbou picture: three layers of 32 columns, each 32 tiles of 8 x 8 high
//
//  Sprite memory, in words: 000-3FF positions, every 20h words one column with
//  the positions of its three layers in words 1 to 3 (across in the low byte,
//  down in the high byte, counted backwards). The tiles of the layers are at
//  400, 800 and C00, 20h for each column. Drawn in the order 2, 3, 1.
//
//  A line is drawn into a line buffer during the line before it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,         // 48 MHz
	input             reset,

	input      [12:1] cpu_a,
	input      [15:0] cpu_d,
	input       [1:0] cpu_we,
	output     [15:0] cpu_q,
	input       [7:0] bgc,         // colour behind the layers
	input             board_flip,
	input             flip,        // added: the whole picture upside down
	input       [3:0] h_adj, v_adj,

	input             wr_col, wr_ga, wr_gb, wr_pal,     // ROM image
	input      [16:0] rom_addr,                         // from the start of each part
	input       [7:0] rom_data,

	output            vbl_tick,
	output reg        ce_pix = 0,
	output reg [11:0] rgb = 0,
	output reg        hblank = 1, vblank = 1, hsync = 0, vsync = 0
);

////////////////////   TIMING   ////////////////////

reg  [2:0] div = 0;
wire       ce = (div == 3'd7);
always @(posedge clk) begin div <= div + 1'd1; ce_pix <= ce; end

wire [8:0] h, v;
wire       line_end, hbl, vbl, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end),
	.hblank(hbl), .vblank(vbl), .hsync(hs), .vsync(vs)
);
assign vbl_tick = line_end & (v == 9'd239);

////////////////////   MEMORIES   ////////////////////

reg  [11:0] sa;
wire [15:0] sq;
ram16 #(12) spr (.clk(clk), .a_addr(cpu_a), .a_din(cpu_d), .a_we(cpu_we), .a_dout(cpu_q), .b_addr(sa), .b_dout(sq));

wire  [7:0] col_q, ga_q, gb_q;
reg  [12:0] col_a;
reg  [15:0] ga_a;
reg  [16:0] gb_a;
ram1 #(13) col (.clk(clk), .we(wr_col), .waddr(rom_addr[12:0]), .din(rom_data), .addr(col_a), .dout(col_q));
ram1 #(16) ga  (.clk(clk), .we(wr_ga),  .waddr(rom_addr[15:0]), .din(rom_data), .addr(ga_a),  .dout(ga_q));   // P6
ram1 #(17) gb  (.clk(clk), .we(wr_gb),  .waddr(rom_addr[16:0]), .din(rom_data), .addr(gb_a),  .dout(gb_q));   // P4, P5

////////////////////   DRAWING   ////////////////////

// The line to draw, as the board counts it
wire [8:0] next = v + 2'd2;                 // shown one line after it is drawn
reg  [7:0] line;
reg        buf_wr = 0;             // line buffer that is drawn into
reg        run = 0;
reg  [1:0] layer;                  // 0, 1, 2 = words 2, 3, 1
reg  [4:0] colm;
reg  [3:0] step;
wire [1:0] word = (layer == 0) ? 2'd2 : (layer == 1) ? 2'd3 : 2'd1;

reg  [7:0] x;
reg  [2:0] row;
reg [15:0] tile;
reg  [7:0] a0, b0;                 // the four dots of the second half

wire [7:0] dy  = board_flip ? line - 8'd249 - sq[15:8] : line + sq[15:8];
wire       fy  = tile[12] ^ board_flip;
wire [2:0] ty  = fy ? ~row : row;

// eight dots, the first at the left
function [3:0] mirror(input [3:0] n); mirror = {n[0], n[1], n[2], n[3]}; endfunction
reg  [7:0] p2, p1, p0;
wire [3:0] a_n = tile[10] ? ga_q[7:4] : ga_q[3:0];
wire [3:0] a_o = tile[10] ? a0[7:4] : a0[3:0];
wire [7:0] n2 = {mirror(a_o), mirror(a_n)}, n1 = {mirror(b0[7:4]), mirror(gb_q[7:4])}, n0 = {mirror(b0[3:0]), mirror(gb_q[3:0])};
function [7:0] rev(input [7:0] n); rev = {mirror(n[3:0]), mirror(n[7:4])}; endfunction

// second stage: writes eight dots while the next tile is being read
reg  [3:0] left = 0;
reg  [8:0] wx;
reg  [4:0] wc;
always @(posedge clk) begin
	if (line_end) begin
		line   <= flip ? 8'd255 - next[7:0] : next[7:0];
		buf_wr <= next[0];
		run    <= (next >= 9'd16) && (next < 9'd240);
		layer  <= 0; colm <= 0; step <= 0;
	end
	else if (run) begin
		step <= step + 1'd1;
		case (step)
			0: sa <= {2'b00, colm, 3'b000, word};
			2: begin                                            // position
				x   <= sq[7:0];
				row <= dy[2:0];
				sa  <= {word, colm, board_flip ? ~dy[7:3] + 5'd1 : dy[7:3]};
			end
			4: tile <= sq;
			5: begin
				col_a <= {tile[13], tile[11:2], tile[15:14]};
				ga_a  <= {tile[11], tile[13], tile[9:0], 1'b1, ty};
				gb_a  <= {tile[11:10], tile[13], tile[9:0], 1'b1, ty};
			end
			6: begin ga_a[3] <= 0; gb_a[3] <= 0; end
			7: begin a0 <= ga_q; b0 <= gb_q; end
			8: begin
				p2 <= board_flip ? rev(n2) : n2; p1 <= board_flip ? rev(n1) : n1; p0 <= board_flip ? rev(n0) : n0;
				wx <= {1'b0, x}; wc <= col_q[4:0]; left <= (tile == 16'h0020) ? 4'd0 : 4'd8;
			end
			15: begin
				colm <= colm + 1'd1;
				if (&colm) begin
					layer <= layer + 1'd1;
					if (layer == 2'd2) run <= 0;
				end
			end
			default: ;
		endcase
	end
	if (left != 0) begin
		left <= left - 1'd1;
		wx <= wx + 1'd1;
		p2 <= {p2[6:0], 1'b0}; p1 <= {p1[6:0], 1'b0}; p0 <= {p0[6:0], 1'b0};
	end
	if (reset) begin run <= 0; left <= 0; end
end
wire [2:0] pix = {p2[7], p1[7], p0[7]};
wire       put = (left != 0) & (pix != 0) & ~wx[8];

////////////////////   LINE BUFFERS   ////////////////////

// The one that is shown is cleared behind the beam
wire [7:0] hx = flip ? ~h[7:0] : h[7:0];
wire       clr = (div == 3'd6) & ~h[8];
wire [7:0] l0, l1;
ram1 #(8) buf0 (.clk(clk), .we(buf_wr ? clr : put), .waddr(buf_wr ? hx : wx[7:0]), .din(buf_wr ? 8'd0 : {wc, pix}), .addr(hx), .dout(l0));
ram1 #(8) buf1 (.clk(clk), .we(buf_wr ? put : clr), .waddr(buf_wr ? wx[7:0] : hx), .din(buf_wr ? {wc, pix} : 8'd0), .addr(hx), .dout(l1));

////////////////////   COLOURS   ////////////////////

reg  [7:0] pen;
wire [3:0] r, g, b, cl, ch;
wire [7:0] pa = (pen[2:0] == 0) ? bgc : {ch, cl};
reg  [7:0] pa_r;
always @(posedge clk) begin
	if (div == 3'd2) pen <= buf_wr ? l0 : l1;
	pa_r <= pa;
end
wire [7:0] ra = rom_addr[7:0];
ram1 #(8, 4) pr (.clk(clk), .we(wr_pal & (rom_addr[10:8] == 0)), .waddr(ra), .din(rom_data[3:0]), .addr(pa_r), .dout(r));
ram1 #(8, 4) pg (.clk(clk), .we(wr_pal & (rom_addr[10:8] == 1)), .waddr(ra), .din(rom_data[3:0]), .addr(pa_r), .dout(g));
ram1 #(8, 4) pb (.clk(clk), .we(wr_pal & (rom_addr[10:8] == 2)), .waddr(ra), .din(rom_data[3:0]), .addr(pa_r), .dout(b));
ram1 #(8, 4) lo (.clk(clk), .we(wr_pal & (rom_addr[10:8] == 3)), .waddr(ra), .din(rom_data[3:0]), .addr(pen),  .dout(cl));
ram1 #(8, 4) hi (.clk(clk), .we(wr_pal & (rom_addr[10:8] == 4)), .waddr(ra), .din(rom_data[3:0]), .addr(pen),  .dout(ch));

always @(posedge clk) if (ce) begin
	hblank <= hbl; vblank <= vbl; hsync <= hs; vsync <= vs;
	rgb    <= (hbl | vbl) ? 12'd0 : {r, g, b};
end

endmodule
