//============================================================================
//  MOS 6560 video interface chip, the early version on the Attack UFO board
//
//    One step per dot (ce_pix), 4 dots per processor cycle.
//    65 cycles = 260 dots per line, 261 lines, not interlaced.
//    Visible: 201 dots and 252 lines (lines 10-260 and line 0).
//
//  Differences of the early version: no multicolour, no reverse mode, only
//  characters of 8 lines, 16 character colours.
//
//  "flip" is not in the chip. It turns the window by exactly 180 degrees in
//  its own place: cells, character lines and dots are read in reverse order,
//  the window and the border stay where they are. So the turned picture is as
//  well centred as the other one.
//
//  Every line of a character reads the matrix again, as the chip does. The
//  character is read one processor cycle after its number and colour.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module vic6560
(
	input             clk,
	input             ce_pix,     // dot clock
	input             ce_cpu,     // last clock of a processor cycle, stops in pause
	input             reset,

	// Processor side
	input             cs,
	input             we,
	input       [3:0] a,
	input       [7:0] din,
	output reg  [7:0] dout,

	// Memory side: data has to be there 3 clocks after the address
	output reg [13:0] vaddr,
	input       [7:0] vdata,
	input       [3:0] vcolor,

	input             flip,
	input       [3:0] h_adj,      // moves the picture, signed, 1 dot steps
	input       [3:0] v_adj,      // signed, 2 line steps
	input             stretch,    // only for simulation: line gets one more cycle

	output reg  [3:0] color,
	output reg        border,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg  [1:0] phase,      // dot of the processor cycle

	output      [9:0] sound       // 0-900
);

////////////////////   REGISTERS   ////////////////////

reg [7:0] r[0:15];
reg [8:0] line = 0;

integer i;
always @(posedge clk) begin
	if (reset) for (i = 0; i < 16; i = i + 1) r[i] <= 8'h00;
	else if (ce_cpu && cs && we) r[a] <= din;
end

always_comb begin
	case (a)
		4'h3:       dout = {line[0], r[3][6:0]};
		4'h4:       dout = line[8:1];
		4'h6, 4'h7: dout = 8'h00;          // no light pen
		4'h8, 4'h9: dout = 8'hFF;          // no pots
		default:    dout = r[a];
	endcase
end

wire  [6:0] org_x   = r[0][6:0];
wire  [7:0] org_y   = r[1];
wire  [6:0] columns = r[2][6:0];
wire  [5:0] rows    = r[3][6:1];
wire [13:0] matrix  = {r[5][7:4], r[2][7], 9'd0};
wire [13:0] chars   = {r[5][3:0], 10'd0};

////////////////////   COUNTERS   ////////////////////

localparam [8:0] H_LEFT = 9'd48, H_RIGHT = 9'd248, H_LAST = 9'd259, V_LAST = 9'd260;

reg  [8:0] h = 0;
wire [8:0] h_next = (h == H_LAST) ? (stretch ? 9'd256 : 9'd0) : h + 1'd1;
wire       line_step = (h == H_LAST) && !stretch;
wire [8:0] line_next = !line_step ? line : (line == V_LAST) ? 9'd0 : line + 1'd1;

assign phase = h[1:0];

always @(posedge clk) if (ce_pix) begin
	h    <= h_next;
	line <= line_next;
end

////////////////////   SYNC   ////////////////////

// The sync moves inside the horizontal blanking. Up and down the whole
// blanked part moves, there is border enough.
wire [8:0] hs_at = 9'd4 - {{5{h_adj[3]}}, h_adj};       // mod 512, see hs_pos
wire [8:0] hs_pos = h_next - hs_at;
wire       hs_on = (hs_at[8] ? (h_next >= hs_at - 9'd252 || h_next < hs_at + 9'd20) : (hs_pos < 9'd20));
wire signed [10:0] vl_raw = $signed({2'b00, line_next}) + $signed({{6{v_adj[3]}}, v_adj, 1'b0});
wire signed [10:0] vl = (vl_raw < 0) ? vl_raw + 11'sd261 : (vl_raw > 11'sd260) ? vl_raw - 11'sd261 : vl_raw;

always @(posedge clk) if (ce_pix) begin
	hblank <= (h_next < H_LEFT) || (h_next > H_RIGHT);
	vblank <= (vl >= 1) && (vl <= 9);
	hsync  <= hs_on;
	if (hs_on && !hsync) vsync <= (vl >= 4) && (vl <= 6);
end

////////////////////   PICTURE   ////////////////////

// Place in the window of the dot that is "ahead" dots after the next one.
// Turned it counts down from the last dot of the window: 8 * cols - 1 - x has
// 7 in the low bits where x has 0, the reads come at the same dots.
function signed [10:0] place_x(input [8:0] hh, input [4:0] ahead, input turn, input [6:0] left, input [6:0] cols);
	reg signed [10:0] x;
	begin
		x = $signed({2'b00, hh}) + $signed({6'd0, ahead}) - $signed({2'b00, H_LEFT}) - $signed({2'b00, left, 2'b00});
		place_x = turn ? $signed({1'b0, cols, 3'b000}) - 11'sd1 - x : x;
	end
endfunction

wire signed [10:0] px  = place_x(h_next, 5'd0, flip, org_x, columns);
wire signed [10:0] px1 = place_x(h_next, 5'd12, flip, org_x, columns);    // number and colour
wire signed [10:0] px2 = place_x(h_next, 5'd8, flip, org_x, columns);     // character

// Lines 10-260 and 0 are visible: 0 counts as 261
wire signed [10:0] ln  = (line_next == 0) ? 11'sd261 : $signed({2'b00, line_next});
wire signed [10:0] wy  = ln - $signed({2'b00, org_y, 1'b0});
wire signed [10:0] py  = flip ? $signed({2'b00, rows, 3'b000}) - 11'sd1 - wy : wy;

wire in_y  = (py >= 0) && (py < $signed({2'b00, rows, 3'b000}));
wire in_x  = (px  >= 0) && (px  < $signed({1'b0, columns, 3'b000}));
wire in_x1 = (px1 >= 0) && (px1 < $signed({1'b0, columns, 3'b000}));
wire in_x2 = (px2 >= 0) && (px2 < $signed({1'b0, columns, 3'b000}));
wire [2:0] first = flip ? 3'd7 : 3'd0;

wire [12:0] row_start = py[8:3] * columns;

reg [2:0] st = 0;
reg       get1 = 0, get2 = 0;
reg [7:0] code = 0, bits_n = 0, bits = 0;
reg [3:0] col1 = 0, col_n = 0, col = 0;

always @(posedge clk) begin
	st <= ce_pix ? 3'd0 : (st == 7) ? 3'd7 : st + 3'd1;
	if (ce_pix) begin
		get1 <= in_y && in_x1 && (px1[2:0] == first);
		get2 <= in_y && in_x2 && (px2[2:0] == first);
		if (in_y && in_x1 && (px1[2:0] == first)) vaddr <= matrix + {1'b0, row_start} + {7'd0, px1[9:3]};
		if (in_y && in_x2 && (px2[2:0] == first)) vaddr <= chars + {3'd0, code, py[2:0]};

		border <= !(in_y && in_x);
		if (in_y && in_x) begin
			if (px[2:0] == first) begin bits <= bits_n; col <= col_n; end
			color <= ((px[2:0] == first) ? bits_n[~px[2:0]] : bits[~px[2:0]]) ?
			         ((px[2:0] == first) ? col_n : col) : r[15][7:4];
		end
		else color <= {1'b0, r[15][2:0]};
	end
	if (st == 3 && get1) begin code <= vdata; col1 <= vcolor; end
	if (st == 3 && get2) begin bits_n <= vdata; col_n <= col1; end
end

////////////////////   SOUND   ////////////////////

// A 7-bit counter per voice counts up from the register value, behind a
// divider by 16, 8, 4 and 2 cycles. When it is full, an 8-bit shift register
// moves by one place. It gets its last bit back inverted, so one whole wave
// is 16 steps. The noise voice clocks a 16-bit shift register with its wave.
reg [3:0] div = 0;
reg [6:0] cnt[0:3];
reg [7:0] sr[0:3];
reg [15:0] lfsr = 0;
wire [3:0] tick = {div[0], &div[1:0], &div[2:0], &div[3:0]};   // noise, C, B, A

integer v;
initial for (v = 0; v < 4; v = v + 1) begin cnt[v] = 0; sr[v] = 0; end

always @(posedge clk) begin
	if (ce_cpu) begin
		div <= div + 1'd1;
		for (v = 0; v < 4; v = v + 1) if (tick[v]) begin
			if (cnt[v] == 7'd127) begin
				cnt[v] <= r[10 + v][6:0] + 7'd1;
				sr[v]  <= {sr[v][6:0], ~sr[v][7] & r[10 + v][7]};
				if (v == 3 && !sr[3][0] && !sr[3][7] && r[13][7])
					lfsr <= {lfsr[14:0], ~(lfsr[3] ^ lfsr[12] ^ lfsr[14] ^ lfsr[15])};
			end
			else cnt[v] <= cnt[v] + 1'd1;
		end
	end
	if (reset) begin for (v = 0; v < 4; v = v + 1) sr[v] <= 0; lfsr <= 0; end
end

wire [2:0] voices = {2'd0, sr[0][0]} + {2'd0, sr[1][0]} + {2'd0, sr[2][0]} + {2'd0, lfsr[0] & r[13][7]};
assign sound = voices * r[14][3:0] * 10'd15;

endmodule
