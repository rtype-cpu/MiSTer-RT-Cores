//============================================================================
//  Himeshikibu / Android, picture
//
//  Background: 64 x 32 tiles of 8 x 8 dots, 4096 tiles, scrolled as a whole.
//
//  Sprites: each line is drawn into a buffer while the line before it is shown.
//  First the 24 sprites of 32 x 32 dots of the middle board (Himeshikibu only,
//  on Android its ROMs read FF, which is see-through), then the 64 sprites of
//  16 x 16 dots of the bottom board. A later sprite covers an earlier one.
//
//  4 bytes per sprite, 16 x 16 at A000-A0FF, 32 x 32 at A100-A15F:
//    0  tile bits 7-0    2  y    3  x bits 7-0
//    1  7-4 colour, 3 x bit 8, 2-0 tile bits 10-8 (32 x 32: 2 flip x, 1-0 tile bits 9-8)
//
//  All graphics have 4 bits per dot, the left dot in the low half of the byte.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,
	input       [8:0] h,
	input       [8:0] v,

	input             flip,         // the board's own flip, port 06 bit 4
	input             turn,         // added: the finished picture turned by 180 degrees
	input       [8:0] scroll_x,
	input       [7:0] scroll_y,

	output     [10:0] map_a,        // B000-BFFF, words
	input      [15:0] map_q,
	output     [16:0] tile_a,
	input       [7:0] tile_q,

	output      [6:0] obj_a,        // A000-A1FF, double words
	input      [31:0] obj_q,

	output reg        rom_rd = 0,
	output reg [19:3] rom_a,
	output reg  [2:0] rom_len,
	input             rom_taken,
	input             rom_burst,
	input      [15:0] rom_q,

	output            line,
	output reg  [9:0] pen,
	output reg        late = 0      // for the simulation: a line was not finished in time
);

// ---------------------------------------------------------------- lines

reg new_line = 0;
always @(posedge clk) new_line <= ce_pix && h == 9'd383;
assign line = new_line;
wire [7:0] next_v = (v == 9'd263) ? 8'd0 : v[7:0] + 1'd1;
reg  [7:0] y;                       // the line being drawn
reg        side = 0;                // the buffer being drawn

wire [7:0] px = turn ? ~h[7:0] : h[7:0];
wire [7:0] py = turn ? 8'd191 - v[7:0] : v[7:0];

// ---------------------------------------------------------------- background

wire [8:0] bx = {1'b0, px ^ {8{flip}}} + scroll_x;
wire [7:0] by = (py ^ {8{flip}}) + scroll_y;
assign map_a  = {by[7:3], bx[8:3]};
assign tile_a = {map_q[11:0], by[2:0], bx[2:1]};
wire [3:0] back = bx[0] ? tile_q[7:4] : tile_q[3:0];

// ---------------------------------------------------------------- sprites

reg   [6:0] scan;                   // 0-23 the large ones, 24-87 the small ones
wire        big   = scan < 7'd24;
assign      obj_a = big ? {2'b10, scan[4:0]} : scan - 7'd24;

wire  [7:0] obj_y = obj_q[23:16];
wire  [8:0] obj_x = {obj_q[11], obj_q[31:24]};
wire  [7:0] row   = flip ? obj_y - y : y + obj_y - 8'd1;
wire        hit   = big ? (row[7:5] == 0 && obj_q[9:8] != 2'd3) : (row[7:4] == 0 && obj_q != 0);

localparam [2:0] LOOK = 0, TEST = 1, DRAW = 2, DONE = 3;
reg   [2:0] state = DONE;
reg   [8:0] left;
reg   [3:0] colour;
reg         back_x, is_big;
reg   [2:0] have, need;             // words in, word being drawn
reg         half;
reg         any;
reg   [3:0] pipe = 0;
reg   [2:0] count;
reg  [15:0] words[0:7];

wire        got  = pipe[3] | (count != 0);
wire [15:0] word = words[need];
wire  [7:0] pair = half ? word[15:8] : word[7:0];
wire  [4:0] n0   = {need, half, 1'b0};
wire  [4:0] last = is_big ? 5'd31 : 5'd15;
wire  [8:0] x0   = left + (back_x ? last - n0 : n0);
wire  [8:0] x1   = back_x ? x0 - 9'd1 : x0 + 9'd1;
wire        ready = any && (have > need || (have == 0));    // have is 0 again after 8 words

// the words come 4 clocks after the start of their burst
always @(posedge clk) begin
	pipe <= {pipe[2:0], rom_burst};
	if (got) words[have] <= rom_q;
	if (pipe[3]) count <= 3'd3; else if (count != 0) count <= count - 1'd1;
	if (got) begin have <= have + 1'd1; any <= 1; end
	if (state == TEST) begin have <= 0; any <= 0; end
end

reg        we0 = 0, we1 = 0;
reg  [6:0] a0, a1;
reg  [7:0] d0, d1;
always @(posedge clk) begin
	we0 <= 0; we1 <= 0;
	if (rom_taken) rom_rd <= 0;
	case (state)
		LOOK: state <= TEST;
		TEST: begin
			left   <= flip ? (big ? 9'd224 : 9'd240) - obj_x : obj_x;
			back_x <= flip ^ (big & obj_q[10]);
			is_big <= big;
			colour <= obj_q[15:12];
			need   <= 0;
			half   <= 0;
			rom_a  <= big ? {{1'b0, obj_q[9:8]} + 3'd2, obj_q[7:0], row[4:0], 1'b0} : {2'b00, obj_q[10:0], row[3:0]};
			rom_len <= big ? 3'd2 : 3'd1;
			if (hit) begin rom_rd <= 1; state <= DRAW; end
			else if (scan == 7'd87) state <= DONE;
			else begin scan <= scan + 1'd1; state <= LOOK; end
		end
		DRAW: if (ready) begin
			{a0, d0} <= x0[0] ? {x1[7:1], colour, pair[7:4]} : {x0[7:1], colour, pair[3:0]};
			{a1, d1} <= x0[0] ? {x0[7:1], colour, pair[3:0]} : {x1[7:1], colour, pair[7:4]};
			we0 <= x0[0] ? (!x1[8] && pair[7:4] != 4'hF) : (!x0[8] && pair[3:0] != 4'hF);
			we1 <= x0[0] ? (!x0[8] && pair[3:0] != 4'hF) : (!x1[8] && pair[7:4] != 4'hF);
			half <= ~half;
			if (half) begin
				need <= need + 1'd1;
				if (need == {is_big, 2'b11}) begin
					if (scan == 7'd87) state <= DONE;
					else begin scan <= scan + 1'd1; state <= LOOK; end
				end
			end
		end
		default: ;
	endcase

	late <= new_line && state != DONE;
	if (new_line) begin
		scan   <= 0;
		state  <= LOOK;
		y      <= turn ? 8'd191 - next_v : next_v;
		side   <= ~side;
		rom_rd <= 0;
	end
end

// ---------------------------------------------------------------- line buffers, even and odd dots

wire       clear = (div == 3'd5);
wire [7:0] q[0:3];
genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : linebuf
	dpram2 #(7) ram
	(
		.clk(clk),
		.a_addr(g[0] ? a1 : a0), .a_din(g[0] ? d1 : d0), .a_we((g[0] ? we1 : we0) & (side == g[1])), .a_dout(),
		.b_addr(px[7:1]), .b_din(8'hFF), .b_we(clear & !h[8] & (side != g[1]) & (px[0] == g[0])), .b_dout(q[g])
	);
end endgenerate

wire [7:0] front = q[{~side, px[0]}];
always @(posedge clk) if (div == 3'd4) pen <= (front[3:0] != 4'hF) ? {2'b10, front} : {2'b00, map_q[15:12], back};

endmodule
