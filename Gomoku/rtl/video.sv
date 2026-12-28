//============================================================================
//  Gomoku Narabe Renju picture
//
//  32 x 32 characters of 8 x 8 dots with 4 colours lie over a board that is
//  made from three PROMs: 8N turns the column into one of 16 positions inside
//  a square of the board, 7P does the same for the line, and 7R says what is
//  there. 256 bytes of RAM hold the stones and the cursors of each square.
//
//  7R    bit 0 board  1 grid line  2 stone  3 cursor
//  RAM   bit 0 black stone  1 white stone  2 black's cursor  3 white's cursor
//  1L    address: 0 board  1 grid line  2 stone or cursor here  3 black  4 white
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,

	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [8:0] h,
	input       [8:0] v,
	input             hb, vb, hs, vs,
	input             flip,
	input             board_on,

	output      [9:0] tile_addr,     // characters and their colours
	input       [7:0] tile_code,
	input       [7:0] tile_attr,
	output reg  [7:0] cell_addr,     // stones
	input       [7:0] cell_data,

	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync
);

wire [7:0] x = h[7:0] ^ {8{flip}};
wire [7:0] y = v[7:0] ^ {8{flip}};

// which square of the board: the board's counters go on every 14 dots
function [3:0] square(input [7:0] p);
	integer i;
	begin
		square = 0;
		for (i = 1; i < 16; i = i + 1) if (p >= 8'(9 + 14 * i)) square = 4'(i);
	end
endfunction

// ---------------------------------------------------------------- PROMs

wire wr_char = rom_wr && (rom_addr[14:12] == 3'd5);
wire wr_col  = rom_wr && (rom_addr[14:8]  == 7'h70);
wire wr_line = rom_wr && (rom_addr[14:8]  == 7'h71);
wire wr_what = rom_wr && (rom_addr[14:8]  == 7'h72);
wire wr_pal  = rom_wr && (rom_addr[14:6]  == 9'h1CC);

wire  [7:0] col, line, what, char_q;
reg  [11:0] char_addr;
dpram #(8,  8) prom_8n (.clk(clk), .a_addr(rom_addr[7:0]),  .a_din(rom_data), .a_we(wr_col),  .a_dout(), .b_addr(8'd6   - x), .b_dout(col));
dpram #(8,  8) prom_7p (.clk(clk), .a_addr(rom_addr[7:0]),  .a_din(rom_data), .a_we(wr_line), .a_dout(), .b_addr(8'd254 - y), .b_dout(line));
reg   [7:0] what_addr;
dpram #(8,  8) prom_7r (.clk(clk), .a_addr(rom_addr[7:0]),  .a_din(rom_data), .a_we(wr_what), .a_dout(), .b_addr(what_addr),  .b_dout(what));
dpram #(12, 8) rom_4r  (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(wr_char), .a_dout(), .b_addr(char_addr),  .b_dout(char_q));

reg [7:0] pal[0:63];    // 1M characters, 1L board
always @(posedge clk) if (wr_pal) pal[rom_addr[5:0]] <= rom_data;

// ---------------------------------------------------------------- pipeline, one dot each

assign tile_addr = {y[7:3], x[7:3]};

reg  [3:0] attr1, attr2;
reg  [1:0] fine1, fine2;
reg  [3:0] sync1, sync2, sync3;
reg  [7:0] char2, what2, cell2;
reg  [5:0] index3;

wire [2:0] fx = x[2:0] ^ {3{tile_attr[6]}};
wire [2:0] fy = y[2:0] ^ {3{tile_attr[7]}};

wire [1:0] pen    = {char2[{1'b1, ~fine2}], char2[{1'b0, ~fine2}]};
wire       cursor = what2[3] & (|cell2[3:2]);
wire       stone  = what2[2] & (|cell2[1:0]);
wire       black  = cursor ? cell2[2] : cell2[0];

wire [7:0] c = pal[index3];
function [7:0] level(input b0, input b1, input b2);
	level = (b0 ? 8'h21 : 8'h00) + (b1 ? 8'h47 : 8'h00) + (b2 ? 8'h97 : 8'h00);
endfunction

always @(posedge clk) if (ce_pix) begin
	char_addr <= {tile_code, fy, fx[2]};
	fine1     <= fx[1:0];
	attr1     <= tile_attr[3:0];
	what_addr <= {line[3:0], col[3:0]};
	cell_addr <= {square(y), square(x)};
	sync1     <= {hb, vb, hs, vs};

	char2 <= char_q;
	fine2 <= fine1;
	attr2 <= attr1;
	what2 <= what;
	cell2 <= cell_data;
	sync2 <= sync1;

	if (pen != 0)      index3 <= {attr2, pen};
	else if (board_on) index3 <= {1'b1, ~black, black, cursor | stone, what2[1:0]};
	else               index3 <= 6'h20;
	sync3 <= sync2;

	rgb <= (sync3[3] | sync3[2]) ? 24'd0 : {level(c[0], c[1], c[2]), level(c[3], c[4], c[5]), level(1'b0, c[6], c[7])};
	{hblank, vblank, hsync, vsync} <= sync3;
end

endmodule
