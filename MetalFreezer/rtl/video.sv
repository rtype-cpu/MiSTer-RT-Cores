//============================================================================
//  Metal Freezer, picture
//
//  From back to front:
//    background  64 x 32 characters of 8 x 8 dots, scrolls along the lines
//    sprites     128 of 16 x 16 dots, the first in the list is in front
//  Both have 16 sets of 16 colours, colour 15 is see-through. Where nothing
//  is drawn the picture is black.
//
//  Every line is drawn into a line buffer while the line before it is shown.
//  A line has 3072 clocks: 33 characters take about 660, a sprite 17.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,          // 0 is the first clock of a dot
	input             flip,         // turn the picture by 180 degrees
	input       [8:0] h,
	input       [8:0] v,
	input       [8:0] v_last,

	input       [8:0] scroll,
	input             tile_bank,
	input             fixed_part,   // the first 8 characters of a column don't scroll

	output     [10:0] tile_a,       // {column, row}
	input      [15:0] tile_q,       // code low, {code high, colour}
	output reg  [6:0] obj_a,
	input      [31:0] obj_q,        // code, attributes, y, x

	output reg        gfx_rd = 0,   // reads words 0, 1, 32 and 33 from gfx_a
	output reg [17:0] gfx_a,
	input             gfx_ok,
	input      [63:0] gfx_q,        // first word in the high bits

	output reg  [8:0] pal_a,        // colour of the dot, stable from div 2
	output reg        black
);

// ---------------------------------------------------------------- the line to draw

wire       start  = (h == 0) & (div == 0);
wire [8:0] v_next = (v == v_last) ? 9'd0 : v + 1'd1;
wire       draw   = (v_next >= 9'd16) && (v_next < 9'd240);
reg        flip_now = 0;
reg  [7:0] line = 0;
always @(posedge clk) if (start) begin
	if (v == 9'd241) flip_now <= flip;
	line <= flip_now ? 8'd255 - v_next[7:0] : v_next[7:0];
end

// ---------------------------------------------------------------- fetch
// Prepares one character or sprite while the one before it is drawn.

localparam [2:0] IDLE = 0, LOOK = 1, WAIT = 2, TEST = 3, READ = 4, HOLD = 5;
reg  [2:0] state = IDLE;
reg        objects;                 // 0 characters, 1 sprites
reg  [5:0] col;                     // 0-32
reg  [8:0] nx;                      // place of the next piece, signed
reg  [3:0] ncolour;
reg [63:0] nbits;
wire       taken;

wire       fixed = fixed_part && (line[7:6] == 0);
wire [8:0] sx    = fixed ? 9'd0 : scroll;
wire [5:0] tcol  = sx[8:3] + col;
assign     tile_a = {tcol, line[7:3]};

wire [7:0] o_code = obj_q[31:24], o_attr = obj_q[23:16], o_y = obj_q[15:8], o_x = obj_q[7:0];
wire [7:0] o_row  = line - o_y;
wire       o_hit  = (line >= o_y) && (o_row[7:4] == 0);

always @(posedge clk) begin
	gfx_rd <= 0;
	case (state)
	LOOK: state <= WAIT;
	WAIT: state <= TEST;
	TEST:
		if (!objects) begin
			gfx_a   <= {1'b0, tile_bank, tile_q[7:4], tile_q[15:8], line[2:0], 1'b0};
			nx      <= {col, 3'd0} - {6'd0, sx[2:0]};
			ncolour <= tile_q[3:0];
			gfx_rd  <= 1;
			state   <= READ;
		end
		else begin
			gfx_a   <= {1'b1, o_attr[6], o_attr[5:4], o_code, 1'b0, o_row[3:0], 1'b0};
			nx      <= {o_attr[7] ^ (flip_now && o_x[7:4] == 4'hF), o_x};
			ncolour <= o_attr[3:0];
			obj_a   <= obj_a - 1'd1;
			if (o_hit) begin gfx_rd <= 1; state <= READ; end
			else if (obj_a == 0) state <= IDLE;
			else state <= LOOK;
		end
	READ: if (gfx_ok) begin nbits <= gfx_q; state <= HOLD; end
	HOLD: if (taken) begin
			if (!objects) begin
				col <= col + 1'd1;
				if (col == 6'd32) begin objects <= 1; obj_a <= 7'd127; end
				state <= LOOK;
			end
			else state <= (obj_a == 7'd127) ? IDLE : LOOK;
		end
	default: ;
	endcase
	if (start) begin
		state <= draw ? LOOK : IDLE;
		objects <= 0; col <= 0;
	end
end

// The highest bit of a sprite's x counts from the other side in a turned
// picture: the program inverts it for x = F0-FF when it turns the picture (it
// swaps the routine at F5D3 for that), so the board must do the same.

// ---------------------------------------------------------------- draw
// One dot per clock. Bytes of a row: A B, C D. A character has its first four
// dots in C D, a sprite in A B.

reg  [3:0] left = 0;                // dots still to draw after this one
reg        busy = 0, solid;
reg  [8:0] x;
reg  [4:0] colour;
reg [63:0] bits;                    // the next dot is in 63:60
assign     taken = (state == HOLD) && (!busy || left == 0);

function [15:0] nib;                // two bytes into four dots
	input [15:0] w; integer i;
	for (i = 0; i < 4; i = i + 1) nib[15 - 4*i -: 4] = {w[15-i], w[11-i], w[7-i], w[3-i]};
endfunction
function [15:0] inv;                // the same with the dots the other way round
	input [15:0] w; reg [15:0] t;
	begin t = nib(w); inv = {t[3:0], t[7:4], t[11:8], t[15:12]}; end
endfunction

always @(posedge clk) begin
	if (busy) begin
		x <= x + 1'd1; bits <= bits << 4; left <= left - 1'd1;
		if (left == 0) busy <= 0;
	end
	if (taken) begin
		busy   <= 1;
		solid  <= ~objects;
		x      <= nx;
		colour <= {~objects, ncolour};
		left   <= objects ? 4'd15 : 4'd7;
		bits   <= objects ? {nib(nbits[63:48]), nib(nbits[47:32]), nib(nbits[31:16]), nib(nbits[15:0])} :
		                    {inv(nbits[47:32]), inv(nbits[63:48]), 32'd0};
	end
	if (start) busy <= 0;
end

wire       we = busy && !x[8] && (solid || bits[63:60] != 4'hF);
wire       half = ~v[0];                         // half of the buffer being drawn
wire [7:0] show_x = flip_now ? 8'd255 - h[7:0] : h[7:0];
wire [8:0] buf_q;
dpram #(9, 9) buffer
(
	.clk(clk),
	.a_addr({half, x[7:0]}), .a_din({colour, bits[63:60]}), .a_we(we), .a_dout(),
	.b_addr({~half, show_x}), .b_dout(buf_q)
);

always @(posedge clk) begin
	pal_a <= buf_q;
	black <= (buf_q[3:0] == 4'hF);
end

endmodule
