//============================================================================
//  Imola Grand Prix: picture for the monitor, with the display panel above it
//
//  The board's line and picture rates are kept. Without the panel a pixel is
//  12 clocks as on the board, with the panel 9 clocks, which makes room for 56
//  more pixels a line: the strip above the (upright) picture, where the cabinet
//  had its LED displays.
//
//  The picture comes from a memory of two pictures: one line behind the board,
//  or the whole picture before for Flip Screen and while the game is paused.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module frame
(
	input             clk,
	input             run,            // changes in the first clock of line 0
	input             pix_ce, pix_on,
	input       [7:0] pix_x, pix_y,
	input       [3:0] pix,
	input             line_start,
	input       [7:0] line,           // of the board, 16-255 have a picture

	input             panel_in, flip_in,
	input       [3:0] h_in, v_in,     // -8 to 7
	input     [119:0] digits,         // 30 digits of 4 bits
	input             gear,           // 1 high

	output reg        ce,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync
);

localparam [8:0] GAME_W = 9'd208, PANEL_H = 9'd56;

// ---------------------------------------------------------------- memory of two pictures

reg         page = 0;
(* ramstyle = "no_rw_check" *) reg [3:0] mem[0:131071];
reg  [16:0] rd_addr;
reg   [3:0] rd_pix;
always @(posedge clk) begin
	if (line_start && line == 0 && run) page <= ~page;
	if (pix_ce & pix_on & run) mem[{page, pix_y, pix_x}] <= pix;
	rd_pix <= mem[rd_addr];
end

// ---------------------------------------------------------------- timing

// The settings change at one place only: the middle of the last blank line, after both syncs. So every pulse stays whole
reg         panel_on = 1, flip = 0;
reg   [3:0] h_adj = 0, v_adj = 0;

wire [8:0] width = panel_on ? GAME_W + PANEL_H : GAME_W;    // 264 of 341, 208 of 256
wire [8:0] left  = panel_on ? 9'd73 : 9'd46;                // sync and back porch before the picture
wire [8:0] sync  = panel_on ? 9'd25 : 9'd19;
wire [8:0] hs_on = 9'd9 + {{5{h_adj[3]}}, h_adj};
wire [3:0] last  = panel_on ? 4'd8 : 4'd11;

reg  [3:0] div = 0;
reg  [8:0] ox = 0;
reg  [7:0] oy = 0;
reg        ovis = 0, rd_page = 0;
reg  [4:0] vline = 0;               // lines after the picture, 1-16
wire       tick = (div == 4'd0);
wire signed [5:0] vs_at = 6'sd4 + {{2{v_adj[3]}}, v_adj};
wire [4:0] vs_on = (vs_at < 6'sd1) ? 5'd1 : vs_at[4:0];

always @(posedge clk) begin
	div <= (div == last) ? 4'd0 : div + 1'd1;
	if (tick && ox != 9'd511) ox <= ox + 1'd1;
	if (tick && line == 8'd16 && ox == 9'd160) {panel_on, flip, h_adj, v_adj} <= {panel_in, flip_in, h_in, v_in};
	if (line_start) begin
		div  <= 0;
		ox   <= 0;
		ovis <= (line == 8'd0) || (line >= 8'd17);
		oy   <= line - 8'd17;
		vline <= line[4:0];
		if (line == 8'd17) rd_page <= (flip | ~run) ? ~page : page;
	end
end

// ---------------------------------------------------------------- upright picture coordinates

// lx counts from the top of the upright picture down, ly from the right to the left
wire [8:0] ax  = ox - left;
wire       avis = ovis && (ox >= left) && (ax < width);
wire [8:0] lx  = flip ? width - 1'd1 - ax : ax;
wire [7:0] ly  = flip ? 8'd239 - oy : oy;
wire [8:0] gx  = panel_on ? lx - PANEL_H : lx;

reg  [7:0] panel[0:16383];
initial $readmemh("rtl/panel.hex", panel);
reg [13:0] p_addr;
reg  [7:0] p_code;
always @(posedge clk) p_code <= panel[p_addr];

reg a_vis, a_game, a_hs, a_vs = 0, a_hb, a_vb;
always @(posedge clk) if (tick) begin
	rd_addr <= {rd_page, ly, gx[7:0]};
	p_addr  <= {lx[5:0], 8'd239 - ly};
	a_game  <= !panel_on || (lx >= PANEL_H);
	a_vis   <= avis;
	a_hb    <= !((ox >= left) && (ax < width));
	a_vb    <= ~ovis;
	a_hs    <= (ox >= hs_on) && (ox < hs_on + sync);
	if (ox == hs_on) a_vs <= ~ovis && (vline >= vs_on) && (vline < vs_on + 5'd3);
end

// ---------------------------------------------------------------- colours

function [6:0] seg7(input [3:0] d);     // segments gfedcba, as MAME's guess: 74LS48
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
	8'd1: p_rgb = 24'hC0C0C0;                                     // places of the best scores
	8'd2: p_rgb = 24'h20B020;                                     // TIME
	8'd3: p_rgb = 24'hC0A020;                                     // SCORE
	8'd4: p_rgb = 24'hC0C0C0;                                     // RESULT, CREDITS
	8'd5: p_rgb = 24'h808080;
	8'd6: p_rgb = gear ? 24'h202020 : 24'hFFFF66;
	8'd7: p_rgb = gear ? 24'hFFFF66 : 24'h202020;
	default: p_rgb = p_segs[p_code[2:0]] ? 24'hFF1A1A : 24'h000000;
endcase

function [7:0] gun(input on, input bright);
	gun = on ? (bright ? 8'hFF : 8'h7F) : 8'h00;
endfunction

always @(posedge clk) begin
	ce <= tick;
	if (tick) begin
		rgb <= !a_vis ? 24'd0 : !a_game ? p_rgb
			: {gun(rd_pix[2], rd_pix[3]), gun(rd_pix[1], rd_pix[3]), gun(rd_pix[0], rd_pix[3])};
		{hblank, vblank, hsync, vsync} <= {a_hb, a_vb, a_hs, a_vs};
	end
end

endmodule
