//============================================================================
//  MC6845 CRT controller, as far as this board uses it
//
//  No cursor, light pen or interlace. The registers start with the values that
//  the game writes, so the sync is right from the first line on.
//
//  hsync and vsync are the chip's, hsync_out and vsync_out are moved by h_adj and
//  v_adj: an addition for the monitor.
//
//  fast is an addition too: 268 lines of 332 dots in place of 288 of 336, for
//  monitors that need about 60 Hz. The program's frame signal then comes in the
//  line after the picture, so that what it changes there still isn't seen.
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

	input       [3:0] h_adj,        // moves the picture in 4 dot steps: 0 to 7, then 8 to 10 for -3 to -1
	input       [3:0] v_adj,        // signed, 1 line steps
	input             fast,

	output reg  [2:0] dot = 0,      // place in the character
	output     [13:0] ma,
	output reg  [4:0] ra = 0,
	output            hblank,
	output            vblank,
	output reg        quick = 0,    // fast, taken over in the middle of the picture
	output            tick,         // once a picture, just after its last line
	output reg        hsync,
	output reg        vsync,
	output reg        hsync_out,
	output reg        vsync_out
);

reg [4:0] sel;
reg [7:0] r0 = 8'h29, r1 = 8'h20, r2 = 8'h26;
reg [7:0] r3 = 8'h22;
reg [6:0] r4 = 7'h23, r6 = 7'h20, r7 = 7'h21;
reg [4:0] r5 = 5'h00, r9 = 5'h07;
reg [13:0] start = 0;

always @(posedge clk) if (wr) begin
	if (~rs) sel <= din[4:0];
	else case (sel)
		5'd0:  r0 <= din;
		5'd1:  r1 <= din;
		5'd2:  r2 <= din;
		5'd3:  r3 <= din;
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
reg  [9:0] line = 0, vs_line = 0;    // lines since the start, line of row r7

assign ma     = row_ma + col;
assign hblank = col >= r1;
assign vblank = row >= r6;

wire [4:0] adj_lines = quick ? 5'd4 : r5;
wire       last_row  = row == (quick ? 7'd32 : r4);
wire       last_line = adj ? (ra + 1'd1 == adj_lines) : (ra == r9 && last_row && adj_lines == 0);

wire       last_dot  = quick ? (col == 8'd41 && dot == 3'd3) : (col == r0 && &dot);

always @(posedge clk) if (ce_dot) begin
	dot <= dot + 1'd1;
	if (&dot | last_dot) begin
		col <= col + 1'd1;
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
		end
	end
end

// ---------------------------------------------------------------- sync

wire [10:0] h      = {col, dot};
wire  [7:0] hs_len = {(r3[3:0] == 0), r3[3:0], 3'd0};
wire [10:0] h_on   = {r2, 3'd0};
wire [10:0] h_on1  = quick ? h_on - 11'd4 : h_on;        // the same time from the sync to the picture
wire [10:0] h_on2  = (ha < 4'd8) ? h_on1 - {ha, 2'b00} : (ha < 4'd11) ? h_on1 + {4'd11 - ha, 2'b00} : h_on1;
wire  [9:0] vs_at  = quick ? 10'd257 : vs_line;
// The fast picture has 12 dark lines: its sync begins in the second one and can only move to a later one, up to the 8th
wire  [9:0] v_on2  = ~quick ? vs_line - {{6{va[3]}}, va} : ~va[3] ? 10'd257 : (va < 4'd10) ? 10'd263 : 10'd257 + (5'd16 - va);
reg   [4:0] cnt = 0, cnt2 = 0;
reg   [3:0] ha = 0, va = 0;

assign tick = ce_dot && h == 11'd8 && row == r6 && ra == 0;

// New positions count from the middle of the picture on, so that no pulse is cut
always @(posedge clk) if (ce_dot && h == 11'd8 && row == {1'b0, r6[6:1]} && ra == 0) {ha, va, quick} <= {h_adj, v_adj, fast};

always @(posedge clk) if (ce_dot) begin
	hsync     <= (h >= h_on)  && (h < h_on + hs_len);
	hsync_out <= (h >= h_on2) && (h < h_on2 + hs_len);

	// From the start of row r7, so many lines as the upper half of r3 says (SY6545, HD46505S)
	if (h == 0) begin
		if (line == vs_at) {vsync, cnt} <= {1'b1, {(r3[7:4] == 0), r3[7:4]} - 5'd1};
		else if (cnt != 0) cnt <= cnt - 1'd1;
		else vsync <= 0;
	end
	// The I/O board makes 0.5 ms of it for the monitor; there is only time for 3 lines in the fast picture
	if (h == h_on2) begin
		if (line == v_on2) {vsync_out, cnt2} <= {1'b1, quick ? 5'd2 : 5'd7};
		else if (cnt2 != 0) cnt2 <= cnt2 - 1'd1;
		else vsync_out <= 0;
	end
end

endmodule
