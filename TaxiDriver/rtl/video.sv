//============================================================================
//  Graphic Techno Taxi Driver, picture
//
//  From back to front:
//    F000       32 x 32 characters, scrolls (town ground)
//    E400/E800  32 x 32 characters of 768, scrolls
//    8000-BFFF  traffic, two maps of 64 x 64 characters of 4 x 4 dots, scrolls
//    C800, D000, D800  three objects of 64 x 64 dots
//    E000       32 x 32 characters
//    C000       radar, 64 x 64 dots in the corner
//    EC00       32 x 32 characters, text
//  Everything has 4 bits per dot, the low half of a byte is the left dot and
//  0 is transparent. See docs/picture.md for where this comes from.
//
//  Every layer has its own memories, so no line buffers are needed: all are
//  read during each dot.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,       // last clock of a dot
	input             flip,         // turn the picture by 180 degrees
	input             hide,         // only the text
	input             map,          // which traffic map is shown
	input             mame_look,    // simulation only, see board.sv
	input       [8:0] h,
	input       [8:0] v,
	input      [63:0] scroll,       // F780-F787, F780 is the lowest byte
	input      [26:0] obj_x,        // three times 9 bits, the first object is the lowest
	input      [26:0] obj_y,
	input       [2:0] obj_on,

	// 00000 text (8 KB)      02000 E000 layer (8 KB)  04000 E400 layer (24 KB)
	// 0A000 F000 layer (8 KB) 0C000 traffic (16 KB)   10000 colours (32 bytes)
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	output      [9:0] tx_a,         // EC00
	input       [7:0] tx_q,
	output      [9:0] l1_a,         // E000
	input       [7:0] l1_q,
	output      [9:0] l3_a,         // E400 and E800
	input       [7:0] l3_q,
	input       [7:0] l3_atq,
	output      [9:0] l4_a,         // F000
	input       [7:0] l4_q,
	output     [12:0] tr_a,         // 8000/A000 and 9000/B000
	input       [7:0] tr_q,
	input       [7:0] tr_atq,
	output     [10:0] rd_a,         // C000
	input       [7:0] rd_q,
	output     [32:0] ob_a,         // C800, D000, D800
	input      [23:0] ob_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

wire [7:0] x = h[7:0] ^ {8{flip}};          // 255 - h
wire [7:0] y = flip ? 8'd223 - v[7:0] : v[7:0];

// ---------------------------------------------------------------- places
// MAME scrolls the F000 layer together with the traffic

reg [7:0] x0, y0, x1, y1, x2, y2, x3, y3, x4, y4;
always @(posedge clk) begin
	x0 <= x;                                   y0 <= y;
	x1 <= x + (mame_look ? 8'd0 : scroll[ 7: 0]); y1 <= y + (mame_look ? 8'd0 : scroll[15: 8]);
	x2 <= x + scroll[23:16];                   y2 <= y + scroll[31:24];
	x3 <= x + scroll[39:32];                   y3 <= y + scroll[47:40];
	x4 <= x + (mame_look ? scroll[23:16] : scroll[55:48]);
	y4 <= y + (mame_look ? scroll[31:24] : scroll[63:56]);
end

assign tx_a = {y0[7:3], x0[7:3]};
assign l1_a = {y1[7:3], x1[7:3]};
assign tr_a = {map, y2[7:2], x2[7:2]};
assign l3_a = {y3[7:3], x3[7:3]};
assign l4_a = {y4[7:3], x4[7:3]};
assign rd_a = {y0[5:0], x0[5:1]};

// ---------------------------------------------------------------- picture ROMs

wire [7:0] tx_d, l1_d, l3_d, l4_d, tr_d;
wire [4:0] rs = rom_addr[16:12];
dpram #(13) rom_tx (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rs[4:1] == 4'd0)), .a_dout(), .b_addr({tx_q, y0[2:0], x0[2:1]}), .b_dout(tx_d));
dpram #(13) rom_l1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rs[4:1] == 4'd1)), .a_dout(), .b_addr({l1_q, y1[2:0], x1[2:1]}), .b_dout(l1_d));
dpram #(13) rom_l4 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rs[4:1] == 4'd5)), .a_dout(), .b_addr({l4_q, y4[2:0], x4[2:1]}), .b_dout(l4_d));
dpram #(14) rom_tr (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rs[4:2] == 3'd3)), .a_dout(), .b_addr({tr_atq[2:0], tr_q, y2[1:0], x2[1]}), .b_dout(tr_d));

// three ROMs
wire [7:0] l3_d0, l3_d1, l3_d2;
wire [12:0] l3_ra = {l3_q, y3[2:0], x3[2:1]};
dpram #(13) rom_l3a (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rs[4:1] == 4'd2)), .a_dout(), .b_addr(l3_ra), .b_dout(l3_d0));
dpram #(13) rom_l3b (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rs[4:1] == 4'd3)), .a_dout(), .b_addr(l3_ra), .b_dout(l3_d1));
dpram #(13) rom_l3c (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rs[4:1] == 4'd4)), .a_dout(), .b_addr(l3_ra), .b_dout(l3_d2));
// The program only uses the attributes 0 to 2, but with 255 taxis its row of taxis runs over
// into this layer. Two address lines for the ROM are a guess, MAME takes the remainder.
wire [7:0] l3_m = l3_atq % 8'd3;
wire [1:0] l3_s = mame_look ? l3_m[1:0] : l3_atq[1:0];
assign l3_d = (l3_s == 2'd0) ? l3_d0 : (l3_s == 2'd1) ? l3_d1 : (l3_s == 2'd2) ? l3_d2 : 8'd0;

function [3:0] nib(input [7:0] d, input right);
	nib = right ? d[7:4] : d[3:0];
endfunction

// MAME takes objects and radar for two dots of 2 bits, the second on top
function [3:0] bitmap(input [7:0] d, input right, input mame);
	reg [3:0] n;
	begin
		n = right ? d[7:4] : d[3:0];
		bitmap = !mame ? n : (n[3:2] != 0) ? {2'b00, n[3:2]} : {2'b00, n[1:0]};
	end
endfunction

// ---------------------------------------------------------------- objects

wire [2:0] ob_hit;
wire [11:0] ob_pen;
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : obj
	reg [8:0] ox, oy;
	always @(posedge clk) begin
		ox <= {1'b0, x} + obj_x[9*i +: 9];
		oy <= {1'b0, y} + obj_y[9*i +: 9];
	end
	assign ob_a[11*i +: 11] = {oy[5:0], ox[5:1]};
	assign ob_hit[i] = obj_on[i] & (ox[8:6] == 0) & (oy[8:6] == 0) & ~(mame_look & (oy[5] | (x0 == 0)));
	assign ob_pen[4*i +: 4] = bitmap(ob_q[8*i +: 8], ox[0], mame_look) & {4{ob_hit[i]}};
end endgenerate

// ---------------------------------------------------------------- mix
// The places are ready one clock after h, the memories two, the ROMs three.

wire [3:0] p4 = nib(l4_d, x4[0]);
wire [3:0] p3 = nib(l3_d, x3[0]);
wire [3:0] p2 = nib(tr_d, x2[0]) & {4{~mame_look}};
wire [3:0] p1 = nib(l1_d, x1[0]);
wire [3:0] p0 = nib(tx_d, x0[0]);
wire [3:0] rb = bitmap(rd_q, x0[0], mame_look);
wire [3:0] pr = (x0[7:6] == 0 && y0[7:6] == 0) ? (mame_look ? {rb[2:0], 1'b0} : rb) : 4'd0;

reg  [3:0] back, front, pen;
always @(posedge clk) begin
	back  <= (ob_pen[11:8] != 0) ? ob_pen[11:8] : (ob_pen[7:4] != 0) ? ob_pen[7:4] : (ob_pen[3:0] != 0) ? ob_pen[3:0] :
	         (p2 != 0) ? p2 : (p3 != 0) ? p3 : p4;
	front <= (pr != 0) ? pr : p1;
	pen   <= (p0 != 0) ? p0 : hide ? 4'd0 : (front != 0) ? front : back;
end

// ---------------------------------------------------------------- colours
// 2 bits each for red, green and blue

wire [7:0] pal_q;
dpram #(5) rom_pal (.clk(clk), .a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[16]), .a_dout(), .b_addr({1'b0, pen}), .b_dout(pal_q));

always @(posedge clk) rgb <= {{4{pal_q[1:0]}}, {4{pal_q[3:2]}}, {4{pal_q[5:4]}}};

endmodule
