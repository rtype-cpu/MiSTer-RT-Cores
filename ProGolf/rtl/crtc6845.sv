//============================================================================
//  MC6845 CRT controller, as far as this board uses it
//
//  No cursor, light pen or interlace. The registers start with the values that
//  the game writes, so the sync is right from the first line on.
//
//  h_adj and v_adj move the sync, short_frame leaves out lines of the vertical
//  blanking, narrow sends the lines of that shorter frame faster: all are
//  additions for the monitor. New values are taken in the middle of a picture,
//  so that no sync is lost or doubled.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module crtc6845
(
	input             clk,
	input             ce_dot,       // eight dots are one character

	input             wr,
	input             rs,           // 0 register number, 1 value
	input       [7:0] din,

	input       [3:0] h_adj,        // signed, moves the picture, 2 dot steps
	input       [3:0] v_adj,        // signed, 1 line steps
	input             short_frame,
	input             narrow,       // only together with short_frame

	output reg  [2:0] dot = 0,      // place in the character
	output     [13:0] ma,
	output reg  [4:0] ra = 0,
	output            hblank,
	output            vblank,
	output            mark,         // one dot long, 16 dots into the first line after the picture
	output reg        hsync,
	output reg        vsync
);

localparam [4:0] SHORT_ADJ    = 5'd14;   // 256 + 14 = 270 lines of 344 dots
localparam [4:0] NARROW_ADJ   = 5'd24;   // 256 + 24 = 280 lines of 332 dots, nearly the same time
localparam [9:0] SHORT_VS_POS = 10'd259;
localparam [9:0] VS_MIN       = 10'd256; // the sync never touches the picture
localparam [9:0] SHORT_VS_MAX = 10'd266;
// Best place on a tube that hides the first lines: the sync right after the picture
localparam [9:0] NARROW_VS_POS = 10'd256;
localparam [4:0] SHORT_VS_LEN = 5'd3;

reg [4:0] sel;
reg [7:0] r0 = 8'h2A, r1 = 8'h20, r2 = 8'h25;
reg [3:0] r3 = 4'h3;
reg [6:0] r4 = 7'h23, r6 = 7'h20, r7 = 7'h21;
reg [4:0] r5 = 5'h08, r9 = 5'h07;
reg [13:0] start = 0;

always @(posedge clk) if (wr) begin
	if (~rs) sel <= din[4:0];
	else case (sel)
		5'd0:  r0 <= din;
		5'd1:  r1 <= din;
		5'd2:  r2 <= din;
		5'd3:  r3 <= din[3:0];
		5'd4:  r4 <= din[6:0];
		5'd5:  r5 <= din[4:0];
		5'd6:  r6 <= din[6:0];
		5'd7:  r7 <= din[6:0];
		5'd9:  r9 <= din[4:0];
		5'd12: start[13:8] <= din[5:0];
		5'd13: start[7:0]  <= din;
		default: ;
	endcase
end

// ---------------------------------------------------------------- counters

reg  [7:0] col = 0;
reg  [6:0] row = 0;
reg        adj = 0;            // the extra lines at the end of the picture
reg [13:0] row_ma = 0;
reg        short_on = 0, narrow_on = 0;
reg  [3:0] h_now = 0, v_now = 0;
reg  [9:0] line = 0, vs_line = 0;    // lines since the start, line of row r7

assign ma     = row_ma + col;
assign hblank = col >= r1;
assign vblank = row >= r6;
assign mark   = line == 10'd256 && col == 8'd1 && &dot;

wire [4:0] adj_lines = narrow_on ? NARROW_ADJ : short_on ? SHORT_ADJ : r5;
wire       last_row  = short_on ? (row + 1'd1 == r6) : (row == r4);
wire       last_dot  = narrow_on ? (col == 8'd41 && dot == 3'd3) : (col == r0 && &dot);
wire       last_line = adj ? (ra + 1'd1 == adj_lines) : (ra == r9 && last_row && adj_lines == 0);

always @(posedge clk) if (ce_dot) begin
	dot <= dot + 1'd1;
	if (&dot) col <= col + 1'd1;
	if (last_dot) begin
		dot  <= 0;
		col  <= 0;
		ra   <= ra + 1'd1;
		line <= line + 1'd1;
		if (last_line) begin
			{ra, row, adj, line} <= 0;
			row_ma <= start;
		end
		else if (!adj && ra == r9) begin
			ra     <= 0;
			row    <= row + 1'd1;
			row_ma <= row_ma + r1;
			if (last_row) adj <= 1;
			if (row + 1'd1 == r7) vs_line <= line + 1'd1;
		end
		if (line == 10'd127) begin
			short_on  <= short_frame;
			narrow_on <= short_frame & narrow;
			h_now     <= h_adj;
			v_now     <= v_adj;
		end
	end
end

// ---------------------------------------------------------------- sync

wire [10:0] h        = {col, dot};
wire [10:0] hs_start = {r2, 3'd0} - (narrow_on ? 11'd12 : 11'd0) - {{6{h_now[3]}}, h_now, 1'b0};
wire  [7:0] hs_len   = {(r3 == 0), r3, 3'd0};
wire  [9:0] vs_want  = (narrow_on ? NARROW_VS_POS : short_on ? SHORT_VS_POS : vs_line) - {{6{v_now[3]}}, v_now};
wire  [9:0] vs_start = (vs_want < VS_MIN) ? VS_MIN : (short_on & ~narrow_on && vs_want > SHORT_VS_MAX) ? SHORT_VS_MAX : vs_want;
reg   [4:0] vs_cnt   = 0;

always @(posedge clk) if (ce_dot) begin
	hsync <= (h >= hs_start) && (h < hs_start + hs_len);
	if (h == hs_start) begin
		if (line == vs_start) begin
			vsync  <= 1;
			vs_cnt <= short_on ? SHORT_VS_LEN - 1'd1 : 5'd15;
		end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
