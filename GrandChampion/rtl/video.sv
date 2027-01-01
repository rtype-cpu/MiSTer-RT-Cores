//============================================================================
//  Grand Champion (Taito, 1981): picture
//
//  Three scrolling tile layers (left half, right half, centre), 32 columns of
//  text that can each be moved, 8 sprites, the player's car with its headlamp,
//  rain, the radar and the fog. Built from the schematics; the page numbers are
//  those of the manual's PDF.
//
//  h counts the dots of a line from the start of the blanking: 0-127 blank,
//  128-383 fetch, and because text, sprites, rain, radar and the blanking itself
//  are 8 dots late the picture is 136-391, the last 8 dots in the next line.
//  Everything below is worked out for the dot h and leaves one dot later.
//
//  `mame` (simulation only) switches to what MAME does where it differs. It is
//  tied to 0 in the core.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// There are 8 sprites and they sit 16 lines lower, from the schematics (pages 35 and 37); this
// differs from MAME, which draws 16.
//
// The mark of the player's own car on the radar is drawn from the schematics (page 36); MAME
// does not model it.
//
// The tile layers lie 4 dots to the left, from the schematics (pages 43, 44 and 47); this
// differs from MAME.
module video
(
	input             clk,
	input             ce,           // last clock of a dot
	input             mame,
	input       [8:0] h,            // 0-383
	input       [7:0] line,         // 16-239 is the picture
	input             show,         // this line is in the picture

	// ROMs: 0A000 characters and sprites, 0C000 left, 0E000 right, 10000 centre,
	// 12000 rain, 12800 headlamp, 13000 car, 14000 PROMs
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	// memories
	output      [9:0] text_a,
	input       [7:0] text_q,
	output reg  [7:0] obj_a,
	input       [7:0] obj_q,
	output      [9:0] rad_a,
	input       [7:0] rad_q,
	output     [10:0] left_a,
	input       [7:0] left_q,
	output     [10:0] right_a,
	input       [7:0] right_q,
	output     [10:0] cen_a,
	input       [7:0] cen_q,

	// registers
	input             change,       // second half of the character ROMs
	input             lamp,
	input             fog,
	input             radar_on,
	input       [3:0] car_tile,
	input       [3:0] rain_tile,
	input       [8:0] side_x,       // scroll of the left and right layers
	input       [8:0] cen_x,
	input             cen_narrow,   // the centre layer repeats after 256 dots
	input             palette,
	input       [7:0] fog_cut,      // the fog that is still held back

	// counters of the board, see board.sv
	input       [7:0] left_y,
	input       [7:0] right_y,
	input       [7:0] cen_y,
	input       [7:0] car_x,
	input       [7:0] car_y,
	input       [3:0] rain_x,
	input       [3:0] rain_y,

	// stable from the fourth clock before the end of dot h
	output            hit_object,
	output            hit_car,
	output            hit_track,
	output            hit_shown,    // the track as shown, for MAME

	output reg [23:0] rgb,          // one dot late
	output reg        visible
);

wire [7:0] x    = {h[7] ^ (h[8:3] != 0), h[6:0]} - 8'd8;   // dot of the picture; the last 8 are at h 0-7
wire       in_x = (h >= 9'd136) || (h < 9'd8);
wire       fetch = (h >= 9'd128);
wire [4:0] cell_n = ~h[7:3] ^ 5'd16;                       // columns count backwards; 128 is dot 0
wire       cell_end = ce && (h[2:0] == 3'd7);

// ---------------------------------------------------------------- text, page 37 and 38
// Dot 0-3 of a cell: scroll of the column, 4-7: its colour. The character is
// read with the sum and goes into the shift registers at the end of the cell.

reg  [7:0] col_y = 0;
reg  [2:0] col_ink = 0, text_ink = 0;
reg  [7:0] text_0 = 0, text_1 = 0, rad = 0;
wire [7:0] chr_0, chr_1;
wire       draw;
reg  [11:0] draw_a;
wire [11:0] chr_a = draw ? draw_a : {change, text_q, col_y[2:0]};
assign text_a = {col_y[7:3], cell_n};
assign rad_a  = {~line[5:1], cell_n};

always @(posedge clk) if (ce) begin
	if (h[2:0] == 3'd1) col_y   <= obj_q + ~line;
	if (h[2:0] == 3'd5) col_ink <= obj_q[2:0];
	if (h[2:0] == 3'd7) begin
		text_0   <= fetch ? chr_0 : 8'd0;
		text_1   <= fetch ? chr_1 : 8'd0;
		text_ink <= col_ink;
		rad      <= (fetch && line[7:6] == 2'b11) ? rad_q : 8'd0;
	end
end
wire [1:0] text_dot  = {text_1[h[2:0]], text_0[h[2:0]]};
wire       radar_dot = rad[h[2:0]] & radar_on;

dpram #(12) rom_chr0 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h0A)), .a_dout(), .b_addr(chr_a), .b_dout(chr_0));
dpram #(12) rom_chr1 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h0B)), .a_dout(), .b_addr(chr_a), .b_dout(chr_1));

// ---------------------------------------------------------------- sprites, page 35 to 38
// The board draws 8 sprites into a line memory during the blanking, 40 first and
// 5C last, so that 5C ends on top. The line counter steps while the third is
// drawn: the first three are compared with the line before. A sprite covers the
// lines y to y+15 (gate 2D wants all four upper bits of y + ~line set).
// MAME: 16 sprites (also 60-7F), the other way round, 16 lines higher.

reg        busy = 0;
reg  [3:0] num;
reg  [4:0] step;
reg  [7:0] sum, code, left;
reg  [2:0] ink;
reg        put = 0;
reg  [7:0] put_x;
reg  [2:0] put_b;
reg  [2:0] put_ink;
assign     draw = busy;
wire [2:0] group = mame ? ~num[3:1] : num[2:0];
wire       high  = mame & ~num[0];
wire [7:0] s_line = (!mame && num < 4'd3) ? line - 1'd1 : line;
wire [3:0] row   = sum[3:0] ^ {4{code[7]}};
wire [3:0] sx    = (step[3:0] - 4'd5) ^ {4{code[6]}};
wire       match = mame ? (sum[7:4] == 4'h0) : (sum[7:4] == 4'hF) && !(line == 8'd16 && num < 4'd3);
wire       last  = mame ? (&num) : (num == 4'd7);

always @(*) begin
	if (busy) case (step)
		5'd0:    obj_a = {3'b010, group, 2'd0};
		5'd1:    obj_a = {2'b01, high, group, 2'd1};
		5'd2:    obj_a = {3'b010, group, 2'd2};
		default: obj_a = {2'b01, high, group, 2'd3};
	endcase
	else obj_a = marker ? {6'b011111, h[1], 1'b1} : {2'b00, cell_n, h[2]};
	draw_a = {change, code[5:0], row[3], sx[3], row[2:0]};
end

always @(posedge clk) begin
	put <= 0;
	if (busy) begin
		step <= step + 1'd1;
		case (step)
			5'd1: sum  <= obj_q + ~s_line;
			5'd2: begin code <= obj_q; if (!match) begin step <= 0; num <= num + 1'd1; busy <= ~last; end end
			5'd3: ink  <= obj_q[2:0];
			5'd4: left <= obj_q;
			default: if (step >= 5'd5) begin                   // 5-20: the 16 dots
				put     <= 1;
				put_x   <= ~(left + (step[4:0] - 5'd5));
				put_b   <= ~sx[2:0];
				put_ink <= ink;
				if (step == 5'd20) begin step <= 0; num <= num + 1'd1; busy <= ~last; end
			end
		endcase
	end
	if (ce && h == 9'd51 && show) begin busy <= 1; num <= 0; step <= 0; end
end
wire [1:0] put_dot = {chr_1[put_b], chr_0[put_b]};
wire       put_we  = put && (put_dot != 0) && (put_x >= 8'h08) && (put_x < 8'hF8);

wire [4:0] spr_q;
wire       wipe = ce & in_x;                               // behind the beam
dpram #(8, 5) line_mem
(
	.clk(clk), .b_clk(clk), .a_addr(in_x ? x : put_x), .a_din(in_x ? 5'd0 : {put_ink, put_dot}), .a_we(in_x ? wipe : put_we), .a_dout(),
	.b_addr(x), .b_dout(spr_q)
);

// "MY RADAR": bytes 7D (line) and 7F (place) set a red mark of 2 x 2 dots. The
// counters 7B/8B start with the picture and the gate 9C answers at FE and FF;
// two flip-flops let it do so on the line that matches and on the next.
// Not in MAME.
wire       marker = (h[8:3] == 6'd15);                     // dots 120-127
reg  [7:0] mark_y = 0, mark_x = 0;
always @(posedge clk) if (ce) begin
	if (h == 9'd121) mark_y <= obj_q;
	if (h == 9'd123) mark_x <= obj_q;
end
wire [7:0] mark_c   = mark_x + x;
wire [7:0] mark_l   = line - mark_y;
wire       mark_dot = (mark_l[7:1] == 0) & (mark_y >= 8'd16) & (&mark_c[7:1]) & ~mame;

// ---------------------------------------------------------------- tiles, page 43, 44 and 47
// The counters take the scroll value during HSYNC and run from dot 80 on. Every
// fourth dot the shift registers take four dots, shown from the next dot on.
// That puts the layers 4 dots to the left of where MAME has them.

reg  [8:0] side_c = 0, cen_c = 0;
wire       load = (h >= 9'd48) && (h < 9'd80);
always @(posedge clk) if (ce) begin
	side_c <= load ? side_x - {6'd0, mame, 2'd0} : side_c + 1'd1;
	cen_c  <= load ? cen_x  - {6'd0, mame, 2'd0} : cen_c + 1'd1;
end
assign left_a  = {side_c[8], left_y[7:3],  side_c[7:3]};
assign right_a = {side_c[8], right_y[7:3], side_c[7:3]};
assign cen_a   = {cen_c[8] & ~cen_narrow, cen_y[7:3], cen_c[7:3]};

wire [7:0] l0, l1, r0, r1, c0, c1;
wire [11:0] lr_a = {left_q,  side_c[2], left_y[2:0]};
wire [11:0] rr_a = {right_q, side_c[2], right_y[2:0]};
wire [11:0] cr_a = {cen_q,   cen_c[2],  cen_y[2:0]};
dpram #(12) rom_l0 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h0C)), .a_dout(), .b_addr(lr_a), .b_dout(l0));
dpram #(12) rom_l1 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h0D)), .a_dout(), .b_addr(lr_a), .b_dout(l1));
dpram #(12) rom_r0 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h0E)), .a_dout(), .b_addr(rr_a), .b_dout(r0));
dpram #(12) rom_r1 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h0F)), .a_dout(), .b_addr(rr_a), .b_dout(r1));
dpram #(12) rom_c0 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h10)), .a_dout(), .b_addr(cr_a), .b_dout(c0));
dpram #(12) rom_c1 (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h11)), .a_dout(), .b_addr(cr_a), .b_dout(c1));

reg  [15:0] left_s = 0, right_s = 0, cen_s = 0;
always @(posedge clk) if (ce) begin
	left_s  <= &side_c[1:0] ? {l0, l1} : {left_s[14:0],  1'b0};
	right_s <= &side_c[1:0] ? {r0, r1} : {right_s[14:0], 1'b0};
	cen_s   <= &cen_c[1:0]  ? {c0, c1} : {cen_s[14:0],   1'b0};
end
wire [3:0] left_dot  = {left_s[15],  left_s[11],  left_s[7],  left_s[3]};
wire [3:0] right_dot = {right_s[15], right_s[11], right_s[7], right_s[3]};
wire [3:0] cen_dot   = {cen_s[15],   cen_s[11],   cen_s[7],   cen_s[3]};
wire [3:0] side_dot  = line[7] ? right_dot : left_dot;

// ---------------------------------------------------------------- the player's car and its headlamp, page 32
// Both follow the same two counters, which run down. The shift registers show the
// car 4 counts late and the lamp 2, and are held clear outside their area.

wire [7:0] car_p  = car_x + (mame ? 8'd8 : 8'd4);
wire [7:0] lamp_p = car_x + (mame ? 8'd8 : 8'd2);
wire       car_in  = (car_y[7:5] == 0) && (mame ? (car_p[7:5] == 0) : (car_x < 8'd28));
wire       lamp_in = (car_y[7] == car_y[6]) && (mame ? (&lamp_p[7:6]) : (&car_x[7:6]) && (car_x < 8'hFE));
wire [7:0] car_q, lamp_q, rain_q;
dpram #(12) rom_car  (.clk(clk), .b_clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h13)), .a_dout(), .b_addr({car_tile, car_y[4:0], car_p[4:2]}), .b_dout(car_q));
dpram #(11) rom_lamp (.clk(clk), .b_clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:11] == 6'h25)), .a_dout(), .b_addr({lamp, ~car_y[6], car_y[5:0], lamp_p[5:3]}), .b_dout(lamp_q));
wire       car_red  = car_in  & car_q[{1'b0, ~car_p[1:0]}];
wire       car_cyan = car_in  & car_q[{1'b1, ~car_p[1:0]}];
wire       lamp_dot = lamp_in & lamp_q[~lamp_p[2:0]];      // HEAD DATA
wire       lit      = lamp & lamp_dot;                     // HEAD VID

// ---------------------------------------------------------------- rain, page 40

wire [3:0] rain_p = {~rain_x[3], rain_x[2:0]};             // 8 dots late
dpram #(11) rom_rain (.clk(clk), .b_clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:11] == 6'h24)), .a_dout(), .b_addr({2'd0, rain_tile, rain_y, rain_p[3]}), .b_dout(rain_q));
wire       rain_dot = (rain_tile != 0) & rain_q[rain_p[2:0]];

// ---------------------------------------------------------------- order, page 36, 39 and 45

wire       text_on = (text_dot != 0);
wire [7:0] ink_q;
dpram #(5) prom_obj (.clk(clk), .b_clk(clk), .a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:5] == 12'hA01)), .a_dout(), .b_addr(text_on ? {text_ink, text_dot} : spr_q), .b_dout(ink_q));
wire       kill = lamp & ~lit & ~text_on;                  // the dark around the light
wire [2:0] own  = kill ? 3'd0 : ~ink_q[2:0];               // red, green, blue of text and sprites
wire       red   = own[2] | mark_dot | car_red  | radar_dot | rain_dot;
wire       green = own[1]            | car_cyan | radar_dot | rain_dot;
wire       blue  = own[0]            | car_cyan | radar_dot | rain_dot;
wire       front = red | green | blue;

// The dark takes away the centre layer only. The board has no gate for the others.
wire [3:0] track = (cen_dot != 0) ? cen_dot & {4{~kill | mame}} : side_dot;
wire [7:0] track_q;
dpram #(5) prom_track (.clk(clk), .b_clk(clk), .a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:5] == 12'hA00)), .a_dout(), .b_addr({palette, track}), .b_dout(track_q));

assign hit_object = ~ink_q[3];
assign hit_car    = car_red;
assign hit_track  = (left_dot != 0) | (right_dot != 0) | (cen_dot != 0);
assign hit_shown  = (track != 0);

// ---------------------------------------------------------------- colours, page 39 and 45
// Full colour is 191, so that there is room for the light: see sim/colours.py.

function [7:0] level3(input [2:0] c, input m);
	case ({m, c})
		4'd0:  level3 = 8'd0;   4'd1:  level3 = 8'd88;  4'd2:  level3 = 8'd25;  4'd3:  level3 = 8'd146;
		4'd4:  level3 = 8'd14;  4'd5:  level3 = 8'd118; 4'd6:  level3 = 8'd43;  4'd7:  level3 = 8'd191;
		4'd8:  level3 = 8'd0;   4'd9:  level3 = 8'd83;  4'd10: level3 = 8'd57;  4'd11: level3 = 8'd140;
		4'd12: level3 = 8'd51;  4'd13: level3 = 8'd134; 4'd14: level3 = 8'd108; 4'd15: level3 = 8'd191;
	endcase
endfunction
function [7:0] level2(input [1:0] c, input m);
	case ({m, c})
		3'd0:  level2 = 8'd0;   3'd1:  level2 = 8'd113; 3'd2:  level2 = 8'd32;  3'd3:  level2 = 8'd191;
		3'd4:  level2 = 8'd0;   3'd5:  level2 = 8'd91;  3'd6:  level2 = 8'd62;  3'd7:  level2 = 8'd153;
	endcase
endfunction

// The fog is a ramp along the line, joined to the colours through diodes: it adds
// about a quarter of what it is brighter than the colour.
wire [9:0] ramp   = {1'b0, x, 1'b0} + {2'd0, x} + {4'd0, x[7:2]} + {5'd0, x[7:3]};         // 3.4 per dot
wire [9:0] fog_at = 10'd464 + {fog_cut, 1'b0};
wire [9:0] fog_v  = (ramp > fog_at) ? ramp - fog_at : 10'd0;
function [7:0] light(input [7:0] c, input [9:0] f, input l, input y);
	reg [9:0] d, s;
	begin
		d = (f > {2'd0, c}) ? f - {2'd0, c} : 10'd0;
		s = {2'd0, c} + {2'd0, d[9:2]} + (l ? 10'd64 : 10'd0) + (y ? 10'd90 : 10'd0);
		light = (s > 10'd255) ? 8'd255 : s[7:0];
	end
endfunction

wire       black = kill & mame;
wire [7:0] r = front ? (red   ? 8'd191 : 8'd0) : black ? 8'd0 : level3(track_q[2:0], mame);
wire [7:0] g = front ? (green ? 8'd191 : 8'd0) : black ? 8'd0 : level3(track_q[5:3], mame);
wire [7:0] b = front ? (blue  ? 8'd191 : 8'd0) : black ? 8'd0 : level2(track_q[7:6], mame);
wire [9:0] f = (fog & ~mame) ? fog_v : 10'd0;
wire       y_light = fog & lamp_dot & ~mame;               // the lamp in the fog is yellow

always @(posedge clk) if (ce) begin
	visible <= in_x & show;
	rgb <= (in_x & show) ? {light(r, f, lit, y_light), light(g, f, lit, y_light), light(b, f, lit, 1'b0)} : 24'd0;
end

endmodule
