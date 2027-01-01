//============================================================================
//  Super Speed Race: picture for the monitor, with the score panel above it
//
//  The board's line and picture rates are kept: 456 x 8 clocks a line, 264
//  lines. Without the panel a pixel is 8 clocks as on the board. With the
//  panel a pixel is 7 clocks, which makes room for 48 more pixels a line, the
//  strip above the (upright) picture where the cabinet had its LED displays.
//
//  Shorter picture, not on the board: for monitors that hide the ends of a
//  line. The dots are sent in 15/16 or 7/8 of the time in a line of the same
//  length, with the middle of the picture where it was.
//
//  The picture comes from a memory of two pictures, one line behind the board,
//  or the whole picture before turned by 180 degrees for Flip Screen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Each gun is off, on through 2.7k or fully on, from the schematics in the Midway manual; this
// differs from MAME, which adds a little light.
module frame
(
	input             clk,
	input             pix_ce, pix_on,
	input             new_pic,        // the board finished a picture
	input             hold,           // pause: the last whole picture stays
	input       [8:0] pix_x,
	input       [7:0] pix_y,
	input       [3:0] pix,
	input             line_start,     // first clock of a line of the board
	input       [8:0] line,           // 0F8-1FF, the line that starts

	input             panel_on, flip_in, pastel,
	input       [3:0] h_adj_in, v_adj_in,   // -8 to 7
	input       [1:0] shorter_in,     // 0 off, 1 15/16, 2 7/8
	input     [103:0] digits,         // 26 digits of 4 bits: 0-3 first place .. 20-23 score, 24-25 time
	input             lamp_over, lamp_ext, gear_low,

	output reg        ce,
	output reg [23:0] rgb,
	output reg        hblank, vblank_o, hsync, vsync
);

localparam GAME_W = 10'd375, PANEL_H = 10'd48;

// ---------------------------------------------------------------- memory of two pictures

reg         page = 0;
(* ramstyle = "no_rw_check" *) reg [3:0] mem[0:262143];
reg  [17:0] rd_addr;
reg   [3:0] rd_pix;
always @(posedge clk) begin
	if (new_pic) page <= ~page;
	if (pix_ce & pix_on) mem[{page, pix_y, pix_x}] <= pix;
	rd_pix <= mem[rd_addr];
end

// ---------------------------------------------------------------- timing

reg        panel = 1, flip = 0;
reg  [3:0] h_adj = 0, v_adj = 0;
reg  [1:0] shorter = 0;
wire [9:0] width = panel ? GAME_W + PANEL_H : GAME_W;    // 423 of 521, 375 of 456
reg  [7:0] dot;                                          // length of a dot in 1/16 clocks
reg  [9:0] left, sync, front;                            // dots before the picture, sync, dots before the sync
always @(*) case ({panel, shorter})
	3'b1_00: {dot, left, sync, front} = {8'd112, 10'd84,  10'd38, 10'd8};
	3'b1_01: {dot, left, sync, front} = {8'd105, 10'd104, 10'd41, 10'd9};
	3'b0_00: {dot, left, sync, front} = {8'd128, 10'd69,  10'd34, 10'd8};
	3'b0_01: {dot, left, sync, front} = {8'd120, 10'd86,  10'd36, 10'd9};
	3'b0_10, 3'b0_11: {dot, left, sync, front} = {8'd112, 10'd106, 10'd39, 10'd9};
	default: {dot, left, sync, front} = {8'd98,  10'd126, 10'd43, 10'd9};
endcase
wire [9:0] hs_on = front + {{6{h_adj[3]}}, h_adj};

reg  [7:0] div = 0;                 // place in the dot, 1/16 clocks
wire [7:0] div_next = div + 8'd16;
reg  [9:0] ox = 0;
reg  [7:0] oy = 0;
reg        ovis = 0, rd_page = 0;
reg  [4:0] vline = 0;               // lines after the picture
wire       tick = (div < 8'd16);
// menu settings are taken over in the middle of the last dark line: no sync pulse is near
always @(posedge clk) if (line == 9'h108 && ox == 10'd256 && tick) {panel, flip, h_adj, v_adj, shorter} <= {panel_on, flip_in, h_adj_in, v_adj_in, shorter_in};
wire signed [5:0] vs_at = 6'sd5 + {{2{v_adj[3]}}, v_adj};
wire [4:0] vs_on = (vs_at < 6'sd1) ? 5'd1 : vs_at[4:0];

always @(posedge clk) begin
	div <= (div_next >= dot) ? div_next - dot : div_next;
	if (tick && ox != 10'd1023) ox <= ox + 1'd1;
	if (line_start) begin
		div  <= 0;
		ox   <= 0;
		ovis <= (line == 9'h0F8) || (line >= 9'h109);
		oy   <= (line == 9'h0F8) ? 8'd247 : line[7:0] - 8'h09;
		vline <= line[4:0] - 5'h18;              // 1 (0F9) to 16 (108)
		if (line == 9'h109) rd_page <= (flip | hold) ? ~page : page;
	end
end

// ---------------------------------------------------------------- upright picture coordinates

// lx counts from the bottom of the upright picture to its top, ly from left to right
wire [9:0] ax  = ox - left;
wire       avis = ovis && (ox >= left) && (ax < width);
wire [9:0] lx  = flip ? width - 1'd1 - ax : ax;
wire [7:0] ly  = flip ? 8'd247 - oy : oy;
wire [9:0] py  = width - 1'd1 - lx;

reg  [7:0] strip[0:16383];
initial $readmemh("rtl/panel.hex", strip);
reg [13:0] p_addr;
reg  [7:0] p_code;
always @(posedge clk) p_code <= strip[p_addr];

reg a_vis, a_game, a_hs, a_vs, a_hb, a_vb;
always @(posedge clk) if (tick) begin
	rd_addr <= {rd_page, ly, lx[8:0]};
	p_addr  <= {py[5:0], ly};
	a_game  <= (lx < GAME_W);
	a_vis   <= avis;
	a_hb    <= !((ox >= left) && (ax < width));
	a_vb    <= ~ovis;
	a_hs    <= (ox >= hs_on) && (ox < hs_on + sync);
	if (ox == hs_on) a_vs <= ~ovis && (vline >= vs_on) && (vline < vs_on + 5'd3);
end

// ---------------------------------------------------------------- colours

function [6:0] seg7(input [3:0] d);     // 7447 / 74LS48, segments gfedcba
	case (d)
		4'd0: seg7 = 7'h3F; 4'd1: seg7 = 7'h06; 4'd2: seg7 = 7'h5B; 4'd3: seg7 = 7'h4F;
		4'd4: seg7 = 7'h66; 4'd5: seg7 = 7'h6D; 4'd6: seg7 = 7'h7C; 4'd7: seg7 = 7'h07;
		4'd8: seg7 = 7'h7F; 4'd9: seg7 = 7'h67; 4'd10: seg7 = 7'h58; 4'd11: seg7 = 7'h4C;
		4'd12: seg7 = 7'h62; 4'd13: seg7 = 7'h69; 4'd14: seg7 = 7'h78; default: seg7 = 7'h00;
	endcase
endfunction

// p_code: 0 nothing, 1-7 words, else digit + 1 and segment
wire [4:0] p_digit = p_code[7:3] - 1'd1;
wire [6:0] p_segs  = seg7(digits[{p_digit, 2'b00} +: 4]);
reg [23:0] p_rgb;
always @(*) case (p_code)
	8'd0: p_rgb = 24'h000000;
	8'd1: p_rgb = 24'hB04058;                                     // names of the scores
	8'd2: p_rgb = 24'h3060C0;                                     // TIME
	8'd3: p_rgb = lamp_over ? 24'hFFFFFF : 24'h1A1A1A;
	8'd4: p_rgb = lamp_ext  ? 24'hFFFFFF : 24'h1A1A1A;
	8'd5: p_rgb = 24'h808080;
	8'd6: p_rgb = gear_low  ? 24'hFFFF66 : 24'h1A1A1A;
	8'd7: p_rgb = gear_low  ? 24'h1A1A1A : 24'hFFFF66;
	default: p_rgb = p_segs[p_code[2:0]] ? 24'hFF262B : 24'h000000;
endcase

// a gun is off, or on through 2.7k (1.8 V without load) or fully on. pastel = the colours of MAME
function [7:0] gun(input on, input bright, input s);
	gun = on ? (bright ? 8'hFF : 8'hB0) : ~s ? 8'h00 : bright ? 8'h6F : 8'h20;
endfunction

always @(posedge clk) begin
	ce <= tick;
	if (tick) begin
		rgb <= !a_vis ? 24'd0 : !a_game ? p_rgb
			: {gun(rd_pix[0], rd_pix[3], pastel), gun(rd_pix[1], rd_pix[3], pastel), gun(rd_pix[2], rd_pix[3], pastel)};
		{hblank, vblank_o, hsync, vsync} <= {a_hb, a_vb, a_hs, a_vs};
	end
end

endmodule
