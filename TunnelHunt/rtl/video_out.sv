//============================================================================
//  Colours, sync and blanking of the picture
//
//  The colour circuit of sheet 8 is analogue: four shade bits set a supply
//  voltage, three times four colour bits take a part of it, and each colour bit
//  that is low also loads the supply. The tables come from sim/colour_table.py.
//
//  Not on the original board: "turn_h" sends the pixels of each row from the
//  last to the first, one row later, and the sync can be moved.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The colours come from the board's PROMs and resistors, from the schematics (sheet 8); this
// differs from MAME, where the hues are made up.
module video_out
(
	input             clk,
	input             ce,         // 12.096 MHz, half pixels
	input             turn_h,
	input       [3:0] h_adj,      // signed, 2 pixels each, + is to the right
	input       [3:0] v_adj,      // 0 to 3, or -12 to -1, + is down

	input       [3:0] shade,
	input       [7:0] prom_bg,    // blue high half, green low half
	input       [7:0] prom_r,     // red high half
	input             hblank,
	input             vblank,
	input       [8:0] h,

	output            ce_pix,
	output reg        o_hblank,
	output reg        o_vblank,
	output reg        o_hsync,
	output reg        o_vsync,
	output reg [23:0] rgb
);

assign ce_pix = ce;

////////////////////   ONE ROW BUFFER   ////////////////////

reg         bank = 0;
reg   [8:0] cnt = 0;
reg  [15:0] row[0:1023];
reg  [15:0] row_q;
wire [15:0] live = {shade, prom_r[7:4], prom_bg};
always @(posedge clk) begin
	if (ce && !hblank) row[{bank, cnt}] <= live;
	row_q <= row[{~bank, ~cnt}];
end

////////////////////   SYNC   ////////////////////

reg        hb = 1, vb = 1, vb_last = 1, hs = 0, vs = 0, new_old = 0, vb_old = 1;
reg  [4:0] line = 0;                 // rows since the picture ended
wire       new_line = (h == 9'd128);
wire [8:0] hs_from  = 9'd176 - {{4{h_adj[3]}}, h_adj, 1'b0};
// 5 bits, -12 to 3
wire [4:0] v_move   = (v_adj < 4) ? {1'b0, v_adj} : {1'b1, v_adj};
wire [4:0] vs_from  = 5'd3 - v_move + 5'(turn_h);

always @(posedge clk) if (ce) begin
	new_old <= new_line;
	if (new_line && !new_old) begin
		vb_old <= vblank;
		line   <= (vblank && !vb_old) ? 5'd0 : (&line) ? line : line + 1'd1;
	end
	vs <= (line >= vs_from) && (line < vs_from + 5'd3);
	hs <= (h >= hs_from) && (h < hs_from + 9'd32);

	cnt <= hblank ? 9'd0 : cnt + 1'd1;
	hb  <= hblank;
	if (hblank && !hb) begin             // the board changes it 4 pixels before the row ends
		bank    <= ~bank;
		vb_last <= vblank;
		vb      <= turn_h ? vb_last : vblank;
	end
end

////////////////////   COLOURS   ////////////////////

function [10:0] by_shade(input [3:0] n);     // supply that the shade bits allow, 5 V = 1000
	case (n)
		0: by_shade = 130;  1: by_shade = 191;  2: by_shade = 237;  3: by_shade = 298;
		4: by_shade = 357;  5: by_shade = 420;  6: by_shade = 467;  7: by_shade = 531;
		8: by_shade = 601;  9: by_shade = 669; 10: by_shade = 721; 11: by_shade = 790;
		12: by_shade = 864; 13: by_shade = 934; 14: by_shade = 988; 15: by_shade = 1059;
	endcase
endfunction
function [10:0] by_load(input [3:0] low);    // supply with this many colour bits low
	case (low)
		0: by_load = 1000; 1: by_load = 955; 2: by_load = 914; 3: by_load = 876;
		4: by_load = 842;  5: by_load = 810; 6: by_load = 780; 7: by_load = 752;
		8: by_load = 727;  9: by_load = 703; 10: by_load = 680; 11: by_load = 659;
		default: by_load = 639;
	endcase
endfunction
function [10:0] part(input [3:0] n);         // what one colour takes of it
	case (n)
		0: part = 0;    1: part = 80;   2: part = 139;  3: part = 220;
		4: part = 297;  5: part = 379;  6: part = 441;  7: part = 524;
		8: part = 616;  9: part = 705;  10: part = 773; 11: part = 863;
		12: part = 959; 13: part = 1051; 14: part = 1122; 15: part = 1214;
	endcase
endfunction
function [7:0] level(input [21:0] p);        // less 0.65 V
	reg signed [22:0] d;
	d = $signed({1'b0, p}) - 23'sd167921;
	level = (d < 0) ? 8'd0 : (d[22:12] > 11'd255) ? 8'd255 : d[19:12];
endfunction

reg  [15:0] pix = 0;
reg  [10:0] vint = 0;
reg  [21:0] mr = 0, mg = 0, mb = 0;
wire  [3:0] low = 4'(!pix[0]) + 4'(!pix[1]) + 4'(!pix[2]) + 4'(!pix[3]) + 4'(!pix[4]) + 4'(!pix[5])
                + 4'(!pix[6]) + 4'(!pix[7]) + 4'(!pix[8]) + 4'(!pix[9]) + 4'(!pix[10]) + 4'(!pix[11]);
wire [10:0] v_s = by_shade(pix[15:12]), v_l = by_load(low);

always @(posedge clk) begin
	if (ce) pix <= turn_h ? row_q : live;
	vint <= (v_s < v_l) ? v_s : v_l;
	mr <= vint * part(pix[11:8]);
	mb <= vint * part(pix[7:4]);
	mg <= vint * part(pix[3:0]);
	if (ce) begin
		rgb      <= (hb | vb) ? 24'd0 : {level(mr), level(mg), level(mb)};
		o_hblank <= hb;
		o_vblank <= vb;
		o_hsync  <= hs;
		o_vsync  <= vs;
	end
end

endmodule
