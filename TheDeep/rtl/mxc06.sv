//============================================================================
//  Data East MXC06, the sprites
//
//  128 entries of four words. Bit 15 of the first word: on. 14, 13: turned.
//  12-11: 1, 2, 4 or 8 tiles high, upwards. 10-9: as many wide, to the left,
//  and each further column takes its tiles from the next entry.
//  8-0: 240 - y. Second word: tile. Third word: colour, flash, 240 - x.
//  A later entry covers an earlier one.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mxc06
(
	input             clk,
	input             reset,
	input             start,
	input       [7:0] line,
	input             flip,
	input             odd_frame,    // flashing sprites show in every second picture

	output reg  [8:0] ram_a,
	input      [15:0] ram_q,

	output reg [15:0] rom_a,        // {tile, half, row}
	output reg        rom_rd = 0,
	input             rom_ok,
	input      [31:0] rom_q,

	output reg        buf_we = 0,
	output      [7:0] buf_x,
	output reg  [7:0] buf_d
);

reg  [3:0] state = 0;
reg  [6:0] entry;
reg  [7:0] ln;
reg        flip_x, flip_y;
reg  [1:0] height;
reg  [2:0] left;                    // further columns
reg  [6:0] row;
reg [12:0] code;
reg  [8:0] sx;
reg  [3:0] colour;
reg        half;

// lines below the top edge of the sprite
wire [7:0] tall   = 8'd16 << ram_q[12:11];
wire [8:0] row_in = {1'b0, ln} - (9'd256 - ram_q[8:0] - {1'b0, tall});
wire       on_line = row_in < {1'b0, tall} && ram_q[15];

// the part of the tile number that counts the rows
wire [2:0] mask = {&height, height[1], |height};
wire [2:0] part = (row[6:4] ^ {3{flip_y}}) & mask;
wire [12:0] tile = {code[12:3], (code[2:0] & ~mask) | part};

// drawing, while the next half is fetched
reg        drawing = 0, d_flip;
reg  [2:0] n;
reg  [8:0] dx;
reg  [3:0] d_colour;
reg [31:0] pix;
wire [3:0] dot = d_flip ? {pix[0], pix[8], pix[16], pix[24]} : {pix[7], pix[15], pix[23], pix[31]};
reg  [7:0] buf_n;
reg        buf_flip;
assign buf_x = buf_flip ? ~buf_n : buf_n;

always @(posedge clk) begin
	rom_rd <= 0;
	buf_we <= 0;

	if (drawing) begin
		buf_we   <= ~dx[8] && (dot != 0);
		buf_n    <= dx[7:0];
		buf_flip <= flip;
		buf_d    <= {d_colour, dot};
		pix      <= d_flip ? pix >> 1 : pix << 1;
		dx       <= dx + 1'd1;
		n        <= n + 1'd1;
		if (n == 3'd7) drawing <= 0;
	end

	case (state)
	4'd0: ;
	4'd1: begin ram_a <= {entry, 2'd0}; state <= 4'd2; end
	4'd2: begin ram_a <= {entry, 2'd1}; state <= 4'd3; end
	4'd3: begin                                                 // first word
		{flip_y, flip_x} <= ram_q[14:13];
		height <= ram_q[12:11];
		left   <= {&ram_q[10:9], ram_q[10], |ram_q[10:9]};
		row    <= row_in[6:0];
		ram_a  <= {entry, 2'd2};
		if (on_line) state <= 4'd4;
		else begin entry <= entry + 1'd1; state <= (&entry) ? 4'd0 : 4'd1; end
	end
	4'd4: begin code <= ram_q[12:0]; state <= 4'd5; end
	4'd5: begin                                                 // third word
		sx     <= 9'd240 - ram_q[8:0];
		colour <= ram_q[15:12];
		half   <= 0;
		state  <= (ram_q[11] & ~odd_frame) ? 4'd10 : 4'd6;
	end
	4'd6: begin
		rom_a  <= {tile[10:0], ~(half ^ flip_x), row[3:0] ^ {4{flip_y}}};
		rom_rd <= 1;
		state  <= 4'd7;
	end
	4'd7: if (rom_ok) state <= 4'd8;
	4'd8: if (!drawing) begin
		pix <= rom_q; d_flip <= flip_x; d_colour <= colour; dx <= half ? sx + 9'd8 : sx;
		drawing <= 1; n <= 0;
		half  <= 1;
		state <= half ? 4'd9 : 4'd6;
	end
	4'd9: begin                                                 // next column
		entry <= entry + 1'd1;
		left  <= left - 1'd1;
		sx    <= sx - 9'd16;
		half  <= 0;
		ram_a <= {entry + 1'd1, 2'd1};
		state <= (&entry) ? 4'd0 : (left == 0) ? 4'd1 : 4'd11;
	end
	4'd10: begin                                                // not shown: skip its columns
		entry <= entry + left + 1'd1;
		state <= ({1'b0, entry} + left >= 8'd127) ? 4'd0 : 4'd1;
	end
	4'd11: state <= 4'd12;
	4'd12: begin code <= ram_q[12:0]; state <= 4'd6; end
	default: state <= 4'd0;
	endcase

	if (start) begin
		ln <= flip ? ~line : line;
		entry <= 0; state <= 4'd1; drawing <= 0;
	end
	if (reset) begin state <= 0; drawing <= 0; end
end

endmodule
