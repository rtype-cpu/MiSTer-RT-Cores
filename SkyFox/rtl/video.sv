//============================================================================
//  Sky Fox, picture
//
//  Each line is drawn into a buffer while the line before it is shown: first
//  the 16 stars of the line, then up to 256 sprites of 8 x 8, 16 x 16 or
//  32 x 32 dots with a byte per dot. FF is see-through. A later sprite covers
//  an earlier one.
//
//  Star ROM: 4 pictures of 8 KB, each 256 lines x 16 stars x (colour, position).
//  Star k of each line is moved by word k of D4E0-D4FF.
//
//  Sprites, 4 bytes at D000-D3FF:
//    0  y    1  x bits 8-1    3  number of the 32 x 32 tile
//    2  7-4 part of the tile, 7 and 3 size, 2 flip y, 1 flip x, 0 x bit 0
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,
	input       [8:0] h,
	input       [7:0] v,

	input       [7:0] ctrl,         // E008
	input             dma,          // E00F: copy sprites and star positions

	output reg [10:0] ram_a,        // D000-D4FF
	input       [7:0] ram_q,

	output     [14:0] star_a,
	input       [7:0] star_q,

	output reg        rom_rd = 0,
	output reg [18:3] rom_a,
	output reg  [2:0] rom_len,
	input             rom_taken,
	input             rom_burst,
	input      [15:0] rom_q,

	output            line,
	output reg  [7:0] pen,
	output reg        late = 0      // for the simulation: a line was not finished in time
);

wire flip_screen = ctrl[0];

// ---------------------------------------------------------------- lines

reg new_line = 0;
always @(posedge clk) new_line <= ce_pix && h == 9'd511;
assign line = new_line;
wire [7:0] next_v = (v == 8'd254) ? 8'd0 : v + 1'd1;
reg  [7:0] y;                       // the line being drawn
reg        side = 0;                // the buffer being drawn

// ---------------------------------------------------------------- copy of the sprite memory

// The board has the sprites and star positions in the 8 KB work RAM and a 2 KB RAM
// on the video side, which E00F fills from it.
reg         dma_on = 0, dma_wr = 0;
reg  [10:0] dma_wa;
always @(posedge clk) begin
	dma_wr <= dma_on;
	dma_wa <= ram_a;
	if (dma) begin dma_on <= 1; ram_a <= 0; end
	else if (dma_on) begin
		ram_a <= ram_a + 1'd1;
		if (ram_a == 11'h4FF) dma_on <= 0;
	end
end

reg   [7:0] scan;
wire [31:0] obj;
genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : objram
	dpram #(8) ram
	(
		.clk(clk),
		.a_addr(dma_wa[9:2]), .a_din(ram_q), .a_we(dma_wr && !dma_wa[10] && dma_wa[1:0] == g), .a_dout(),
		.b_addr(scan), .b_dout(obj[g*8 +: 8])
	);
end endgenerate

// ---------------------------------------------------------------- stars

reg        stars = 0;
reg  [3:0] star;
reg  [1:0] step;
reg        pos0, star_wr = 0;
reg  [7:0] star_pen;
reg  [8:0] star_x;
wire [7:0] star_line = y - 1'd1;
assign star_a = {ctrl[2:1], star_line, star, step[0]};
wire [7:0] pos_q;
dpram #(5) pos_ram
(
	.clk(clk),
	.a_addr(dma_wa[4:0]), .a_din(ram_q), .a_we(dma_wr && dma_wa[10] && dma_wa[7:5] == 3'd7), .a_dout(),
	.b_addr({star, step[0]}), .b_dout(pos_q)
);

always @(posedge clk) begin
	star_wr <= 0;
	if (stars) begin
		step <= step + 1'd1;
		case (step)
			2'd1: begin pos0 <= pos_q[7]; star_pen <= star_q; end
			2'd2: begin
				star_x  <= {star_q, 1'b0} + {pos_q, pos0} + 9'h05B;
				star_wr <= !(ctrl[3] && ctrl[5:4] == star_pen[1:0]);
			end
			2'd3: begin
				star <= star + 1'd1;
				if (&star) stars <= 0;
			end
			default: ;
		endcase
	end
	if (new_line) begin stars <= 1; star <= 0; step <= 0; y <= next_v; side <= ~side; end
end

// ---------------------------------------------------------------- sprites

reg        scanning = 0, look = 0, stars_old = 0;
wire       size32 = obj[23] & obj[19];
wire       size16 = ~obj[23] & obj[19];
wire [5:0] size   = size32 ? 6'd32 : size16 ? 6'd16 : 6'd8;
wire       flip_x = obj[17] ^ flip_screen;
wire       flip_y = obj[18] ^ flip_screen;
wire [8:0] obj_x  = {obj[15:8], obj[16]};
wire [8:0] left   = flip_screen ? 9'd0 - obj_x - size : obj_x;
wire [7:0] top    = flip_screen ? 8'd0 - obj[7:0] - size : obj[7:0];
wire [7:0] dy     = y - top;
wire       hit    = dy < size;
wire [4:0] row    = (flip_y ? size[4:0] - 5'd1 - dy[4:0] : dy[4:0]) & (size[4:0] - 5'd1);
wire [8:0] tile   = {obj[31] & ctrl[7], obj[31] & ~ctrl[7], obj[30:24]};
wire [4:0] tile_y = size32 ? row : size16 ? {obj[21], row[3:0]} : {obj[23:22], row[2:0]};
wire [1:0] tile_x = size32 ? 2'd0 : size16 ? {obj[20], 1'b0} : obj[21:20];
reg  [8:0] want_x, act_x;
reg        want_back, act_back;     // from right to left

always @(posedge clk) begin
	stars_old <= stars;
	if (rom_taken) begin
		rom_rd   <= 0;
		act_x    <= want_x;
		act_back <= want_back;
	end
	if (rom_burst) act_x <= act_back ? act_x - 9'd8 : act_x + 9'd8;

	if (scanning) begin
		look <= 1;
		if (look && !(hit && rom_rd)) begin
			look <= 0;
			scan <= scan + 1'd1;
			if (&scan) scanning <= 0;
			if (hit) begin
				rom_rd    <= 1;
				rom_a     <= {tile, tile_y, tile_x};
				rom_len   <= size[5:3];
				want_x    <= flip_x ? left + size - 9'd1 : left;
				want_back <= flip_x;
			end
		end
	end
	else if (stars_old && !stars) begin scanning <= 1; look <= 0; scan <= 0; end

	late <= new_line & (scanning | rom_rd | stars);
	if (new_line) begin scanning <= 0; rom_rd <= 0; end
end

// The words come 4 clocks after the start of their burst.
reg  [3:0] pipe = 0;
reg [39:0] pipe_x;
reg  [1:0] word;
reg        words = 0;
reg  [8:0] cur_x;
reg        cur_back;
wire       got  = pipe[3] | words;
wire [8:0] x0   = pipe[3] ? pipe_x[38:30] : cur_x;
wire       back = pipe[3] ? pipe_x[39] : cur_back;
wire [8:0] x1   = back ? x0 - 9'd1 : x0 + 9'd1;
always @(posedge clk) begin
	pipe   <= {pipe[2:0], rom_burst};
	pipe_x <= {pipe_x[29:0], act_back, act_x};
	if (got) begin
		cur_x    <= back ? x0 - 9'd2 : x0 + 9'd2;
		cur_back <= back;
		word     <= pipe[3] ? 2'd1 : word + 1'd1;
		words    <= pipe[3] | (word != 2'd3);
	end
end

// ---------------------------------------------------------------- line buffers, even and odd dots

reg        we0 = 0, we1 = 0;
reg  [7:0] a0, a1, d0, d1;
always @(posedge clk) begin
	if (got) begin
		{a0, d0} <= x0[0] ? {x1[8:1], rom_q[15:8]} : {x0[8:1], rom_q[7:0]};
		{a1, d1} <= x0[0] ? {x0[8:1], rom_q[7:0]} : {x1[8:1], rom_q[15:8]};
		we0 <= x0[0] ? (rom_q[15:8] != 8'hFF) : (rom_q[7:0]  != 8'hFF);
		we1 <= x0[0] ? (rom_q[7:0]  != 8'hFF) : (rom_q[15:8] != 8'hFF);
	end
	else begin
		{a0, d0} <= {star_x[8:1], star_pen};
		{a1, d1} <= {star_x[8:1], star_pen};
		we0 <= star_wr & ~star_x[0];
		we1 <= star_wr &  star_x[0];
	end
end

wire       clear = (div == 3'd4);
wire [7:0] q[0:3];
generate for (g = 0; g < 4; g = g + 1) begin : linebuf
	dpram2 #(8) ram
	(
		.clk(clk),
		.a_addr(g[0] ? a1 : a0), .a_din(g[0] ? d1 : d0), .a_we((g[0] ? we1 : we0) & (side == g[1])), .a_dout(),
		.b_addr(h[8:1]), .b_din(8'hFF), .b_we(clear & (side != g[1]) & (h[0] == g[0])), .b_dout(q[g])
	);
end endgenerate

always @(posedge clk) if (div == 3'd3) pen <= q[{~side, h[0]}];

endmodule
