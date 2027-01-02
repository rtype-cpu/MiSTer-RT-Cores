//============================================================================
//  Taiyo boards, picture
//
//  Every line is drawn into line buffers while the line before it is shown.
//
//  Chinese Hero: a scrolling layer of 64 x 32 characters and 64 sprites of
//  16 x 16 or 32 x 32 dots that can shrink in 8 steps. Which dots a shrunk
//  sprite keeps, which colours are see-through and which characters cover the
//  sprites is read from the board's own PROMs. PROM IC28, which MAME loads and does not
//  use, picks the layer on the schematic. Its contents give the same order as the rule here.
//
//  Dynamic Ski: 36 x 28 fixed characters and 64 sprites of 16 x 16 dots.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [2:0] div,          // 0 is the first clock of a dot
	input             ski,          // Dynamic Ski
	input             flip,         // turn the picture by 180 degrees
	input             flip_latch,   // the board's own signal to turn the picture
	input       [8:0] h,
	input       [8:0] v,
	input       [7:0] scroll_x,
	input       [7:0] scroll_y,

	// 00000 characters (16 KB)  08000 sprites (32 KB)
	// 10000 third sprite bit (16 KB)  14000 PROMs
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	output reg [11:0] vram_a,       // character memory
	input       [7:0] vram_q,
	output reg [12:0] ram_a,        // memory with the sprite list
	input       [7:0] ram_q,

	output reg [23:0] rgb           // stable at the end of the dot
);

// ---------------------------------------------------------------- PROMs
// Chinese Hero: 000 red, 100 green, 200 blue, 400 width, 600 height,
//               800 character over sprite, 900 sprite dot visible
// Dynamic Ski:  000 colours low, 020 colours high, 040 characters, 140 sprites

wire       prom_wr = rom_wr & (rom_addr[16:12] == 5'b10100);
reg [11:0] prom_a;
reg  [8:0] zoomx_a, zoomy_a;
reg  [7:0] cover_a, seen_a;
wire [7:0] prom_q, zoomx_q, zoomy_q, cover_q, seen_q;
dpram #(12) prom_colour (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(prom_wr), .a_dout(), .b_addr(prom_a), .b_dout(prom_q));
dpram #(9)  prom_width  (.clk(clk), .a_addr(rom_addr[8:0]),  .a_din(rom_data), .a_we(prom_wr & (rom_addr[11:9] == 3'd2)), .a_dout(), .b_addr(zoomx_a), .b_dout(zoomx_q));
dpram #(9)  prom_height (.clk(clk), .a_addr(rom_addr[8:0]),  .a_din(rom_data), .a_we(prom_wr & (rom_addr[11:9] == 3'd3)), .a_dout(), .b_addr(zoomy_a), .b_dout(zoomy_q));
dpram #(8)  prom_cover  (.clk(clk), .a_addr(rom_addr[7:0]),  .a_din(rom_data), .a_we(prom_wr & (rom_addr[11:8] == 4'd8)), .a_dout(), .b_addr(cover_a), .b_dout(cover_q));
dpram #(8)  prom_seen   (.clk(clk), .a_addr(rom_addr[7:0]),  .a_din(rom_data), .a_we(prom_wr & (rom_addr[11:8] == 4'd9)), .a_dout(), .b_addr(seen_a), .b_dout(seen_q));

// ---------------------------------------------------------------- picture ROMs

reg  [13:0] chr_a;
reg  [14:0] obj_a;
wire  [7:0] chr_q, obj_q, obj3_q;
reg  [13:0] obj3_a;
dpram #(14) chr_rom  (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(~rom_data), .a_we(rom_wr & (rom_addr[16:14] == 3'b000)), .a_dout(), .b_addr(chr_a), .b_dout(chr_q));
dpram #(15) obj_rom  (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(~rom_data), .a_we(rom_wr & (rom_addr[16:15] == 2'b01)),  .a_dout(), .b_addr(obj_a), .b_dout(obj_q));
dpram #(14) obj3_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(~rom_data), .a_we(rom_wr & (rom_addr[16:14] == 3'b100)), .a_dout(), .b_addr(obj3_a), .b_dout(obj3_q));

// ---------------------------------------------------------------- the line to draw

localparam [8:0] LAST_DOT = 9'd287;
wire       start   = (h == 0) & (div == 0);
wire [8:0] v_next  = (v == 9'd263) ? 9'd0 : v + 1'd1;

// Dynamic Ski's program mirrors the x of every sprite (352 - x) for player 2 of a
// cocktail table, but not y and not the image. So its flip latch turns the characters,
// the sprites' lines and the dots inside a sprite, but not the place of a sprite on the
// line. No version of Chinese Hero uses its latch, there it turns everything.
reg        turn = 0, obj_turn = 0, obj_mirror = 0;
reg  [7:0] line;                                   // the picture's own line, before turning
always @(posedge clk) begin
	if (ce_pix && v == 9'd240) begin
		turn       <= flip ^ flip_latch;
		obj_turn   <= flip ^ (flip_latch & ~ski);
		obj_mirror <= flip_latch & ski;
	end
	if (h == 9'd383 && ce_pix) line <= turn ? 8'd223 - v_draw[7:0] : v_draw[7:0];
end
wire [8:0] v_draw = (v >= 9'd262) ? v - 9'd262 : v + 9'd2;   // at the end of line v
wire       draw   = (v_next < 9'd224);
wire       bank   = ~v[0];                         // half of the buffers being drawn

// ---------------------------------------------------------------- characters
// One dot every two clocks: code, colour, picture ROM, cover PROM, buffer.

reg        chr_run = 0, chr_phase = 0;
reg  [8:0] chr_d;
wire       chr_done = ~chr_run;
always @(posedge clk) begin
	if (start) begin chr_run <= draw; chr_phase <= 0; chr_d <= 0; end
	else if (chr_run) begin
		chr_phase <= ~chr_phase;
		if (chr_phase) begin
			chr_d <= chr_d + 1'd1;
			if (chr_d == LAST_DOT) chr_run <= 0;
		end
	end
end

// Chinese Hero scrolls. Dynamic Ski keeps the two columns at each side of the
// picture in the hidden rows of its 32 x 32 characters.
wire [8:0] hero_x = chr_d + {1'b0, scroll_x} - 9'd24;
wire [7:0] hero_y = line + scroll_y + 8'd16;
wire [7:0] ski_y  = line + 8'd16;
wire [8:0] ski_x  = chr_d - 9'd16;
wire [9:0] ski_cell = (chr_d < 9'd16) ? {4'b1111, chr_d[3], ski_y[7:3]} :
                      (chr_d >= 9'd272) ? {4'b0000, chr_d[3], ski_y[7:3]} : {ski_y[7:3], ski_x[7:3]};
wire [10:0] cell_a = ski ? {1'b0, ski_cell} : {hero_y[7:3], hero_x[8:3]};

wire [2:0] sub_x = ski ? chr_d[2:0] : hero_x[2:0];
wire [2:0] sub_y = ski ? ski_y[2:0] : hero_y[2:0];

reg  [7:0] code;
reg  [2:0] sub_x1;
reg  [8:0] d1, d2, d3;
reg        go1 = 0, go2 = 0, go3 = 0;
wire [2:0] sub_xf = sub_x1 ^ {3{~ski & vram_q[7]}};
always @(*) chr_a = {ski ? vram_q[6:5] : vram_q[1:0], code, sub_y, sub_xf[2]};

reg  [4:0] col2, col3;
reg        over2, over3;
reg  [1:0] sub2, pen3;
wire [1:0] chr_pen = {chr_q[{1'b1, ~sub2}], chr_q[{1'b0, ~sub2}]};
always @(*) cover_a = {1'b0, col2, chr_pen};

always @(posedge clk) begin
	// the code arrives in the second half, the colour in the next first half
	if (chr_phase) begin code <= vram_q; sub_x1 <= sub_x; d1 <= chr_d; end
	go1 <= chr_run & chr_phase;
	go2 <= go1;
	if (go1) begin
		col2  <= ski ? {1'b0, vram_q[3:0]} : vram_q[6:2];
		over2 <= vram_q[7];
		sub2  <= sub_xf[1:0];
		d2    <= d1;
	end
	go3 <= go2;
	if (go2) begin pen3 <= chr_pen; col3 <= col2; over3 <= over2; d3 <= d2; end
end
wire       chr_over = ski ? over3 & ~&pen3 : cover_q[1];

// ---------------------------------------------------------------- sprites
// Drawn from the last to the first, so the first one ends on top.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_DRAW = 2'd2, S_WAIT = 2'd3;
reg  [1:0] obj_state = S_IDLE;
reg        obj_wait = 0;
reg  [5:0] obj_n;
reg  [3:0] step;
reg  [7:0] b[8];                        // Dynamic Ski: 0 y, 1 x, 2 bank, 3 high x, 4 code, 5 colour
reg  [4:0] dot;

reg  [2:0] byte_at;
always @(*) case (step)
	4'd0: byte_at = 3'd0;
	4'd1: byte_at = 3'd2;
	4'd2: byte_at = 3'd3;
	4'd3: byte_at = 3'd1;
	default: byte_at = step[2:0];
endcase
always @(*) begin
	if (ski) ram_a = {1'b0, step[1], 4'b0111, obj_n, step[0]};       // 380 y, x   B80 bank, high x
	else     ram_a = {4'b1111, obj_n, byte_at};
	if (!ski)          vram_a = {chr_phase, cell_a};
	else if (chr_done) vram_a = {5'b10111, obj_n, step[0]};          // B80 code, colour
	else               vram_a = {1'b0, chr_phase, cell_a[9:0]};
end

// height
wire       small_y = ~b[2][7], flip_y = b[1][7];
wire       small_x = ~b[2][6], flip_x = b[1][6];
wire [7:0] top     = 8'd209 - b[0] + ((small_y & ~flip_y) ? 8'd16 : 8'd0);
wire [7:0] down    = line - top;                                            // line inside the sprite
wire       in_y    = (down < (small_y ? 8'd16 : 8'd32));
always @(*) zoomy_a = {~small_y, b[3][2:0], down[4] & ~small_y, down[3:0]};
wire [7:0] ski_down = line + b[0] + 8'd32;
wire       ski_in   = (ski_down < 8'd16);
reg        half_y;
reg  [3:0] row;

// place on the line
wire [8:0] hero_left = {1'b0, b[4]} + {b[5][0], 8'd0} - b[5];                // x + 255 * high byte
wire [9:0] left = ski ? {2'b00, b[1]} + {1'b0, b[3][0], 8'd0} - 10'd40
                      : {1'b0, hero_left} - 10'd39 - ((small_x & flip_x) ? 10'd16 : 10'd0);

wire [4:0] last_dot = (ski | small_x) ? 5'd15 : 5'd31;
wire       fx = ski ? b[4][7] ^ obj_mirror : flip_x;
wire [3:0] px = dot[3:0] ^ {4{fx}};
wire [5:0] bsel = b[2][5:0];
wire       region = (bsel[5:2] == 4'h6) | (bsel[5:2] == 4'hF);
wire       second = (bsel[5:2] == 4'h9) | (bsel[5:2] == 4'hF);
wire [6:0] hero_code = {bsel[0], b[1][5:0]} + {3'd0, dot[4] ^ flip_x, 2'd0, half_y};
wire [8:0] ski_code  = {b[2][2:0], 6'd0} + {3'd0, b[4][5:0]};
always @(*) begin
	obj_a   = ski ? {ski_code, row[3], px[3], row[2:0], px[2]} : {region, second, hero_code, row[3], px[3], row[2:0], px[2]};
	obj3_a  = {region, hero_code, row[3], px[3], row[2:0], px[2]};
	zoomx_a = {~small_x, b[7][2:0], dot[4], dot[3:0]};
end

reg        o1 = 0, o2 = 0, o3 = 0;
reg  [1:0] px1;
reg  [4:0] dot1;
reg  [9:0] x2, x3;
reg  [2:0] pen_2, pen_3;
wire [9:0] x1 = left + (ski ? {5'd0, dot1} : {5'd0, dot1[4], zoomx_q[3:0]});
wire [2:0] pen1 = {second ? obj3_q[{1'b1, ~px1}] : obj3_q[{1'b0, ~px1}], obj_q[{1'b1, ~px1}], obj_q[{1'b0, ~px1}]};
wire [4:0] hero_col = b[6][5:1];
always @(*) seen_a = {hero_col, pen_2};

always @(posedge clk) begin
	o1 <= 0;
	case (obj_state)
	S_IDLE: ;
	S_READ: begin
		step <= step + 1'd1;
		if (!ski) begin
			case (step)
				4'd1: b[0] <= ram_q;
				4'd2: b[2] <= ram_q;
				4'd3: b[3] <= ram_q;
				4'd4: b[1] <= ram_q;
				4'd5: b[4] <= ram_q;
				4'd6: b[5] <= ram_q;
				4'd7: b[6] <= ram_q;
				4'd8: b[7] <= ram_q;
				default: ;
			endcase
			if (step == 4'd6) begin
				half_y <= (down[4] & ~small_y) ^ flip_y;
				row    <= zoomy_q[3:0] ^ {4{flip_y}};
				if (!in_y || !zoomy_q[4]) next_obj;
			end
			if (step == 4'd8) begin obj_state <= S_DRAW; dot <= 0; end
		end
		else begin
			case (step)
				4'd1: begin b[0] <= ram_q; b[4] <= vram_q; end
				4'd2: begin b[1] <= ram_q; b[5] <= vram_q; end
				4'd3: b[2] <= ram_q;
				4'd4: b[3] <= ram_q;
				default: ;
			endcase
			if (step == 4'd4) begin
				row <= ski_down[3:0] ^ {4{b[4][6]}};
				if (!ski_in) next_obj;
				else begin obj_state <= S_DRAW; dot <= 0; end
			end
		end
	end
	S_DRAW: begin
		o1 <= 1;
		dot <= dot + 1'd1;
		if (dot == last_dot) obj_state <= S_WAIT;
	end
	S_WAIT: if (!o1 && !o2) next_obj;
	endcase

	px1 <= px[1:0]; dot1 <= dot;
	o2 <= o1 & (ski | zoomx_q[4]);
	x2 <= x1; pen_2 <= pen1;
	o3 <= o2; x3 <= x2; pen_3 <= pen_2;

	if (start) begin
		obj_n <= 6'd63; step <= 0;
		obj_state <= (draw && !ski) ? S_READ : S_IDLE;
		obj_wait  <= draw & ski;
	end
	else if (obj_wait && chr_done) begin obj_wait <= 0; obj_state <= S_READ; end
end
task next_obj;
	begin
		step  <= 0;
		obj_n <= obj_n - 1'd1;
		obj_state <= (obj_n == 0) ? S_IDLE : S_READ;
	end
endtask

wire       obj_we = o3 & (x3 < 10'd288) & (ski ? ~&pen_3[1:0] : seen_q[0]);
wire [7:0] obj_pen = ski ? {2'b00, b[5][3:0], pen_3[1:0]} : {hero_col, pen_3};

// ---------------------------------------------------------------- line buffers
// The half being shown is cleared behind the beam.

wire [8:0] chr_show = turn ? LAST_DOT - h : h;
wire [8:0] obj_show = obj_turn ? LAST_DOT - h : h;
wire       wipe   = (div == 3'd3) & (h < 9'd288);
wire [7:0] chr_b, obj0_b, obj1_b;
wire       obj0_v, obj1_v;
wire       show = v[0];
dpram #(10) chr_buf
(
	.clk(clk),
	.a_addr({bank, d3}), .a_din({chr_over, col3, pen3}), .a_we(go3), .a_dout(),
	.b_addr({show, chr_show}), .b_dout(chr_b)
);
dpram #(9, 9) obj_buf0
(
	.clk(clk),
	.a_addr(bank ? obj_show : x3[8:0]), .a_din(bank ? 9'd0 : {1'b1, obj_pen}), .a_we(bank ? wipe : obj_we), .a_dout(),
	.b_addr(obj_show), .b_dout({obj0_v, obj0_b})
);
dpram #(9, 9) obj_buf1
(
	.clk(clk),
	.a_addr(bank ? x3[8:0] : obj_show), .a_din(bank ? {1'b1, obj_pen} : 9'd0), .a_we(bank ? obj_we : wipe), .a_dout(),
	.b_addr(obj_show), .b_dout({obj1_v, obj1_b})
);

// ---------------------------------------------------------------- colours

wire       obj_v = show ? obj1_v : obj0_v;
wire [7:0] obj_b = show ? obj1_b : obj0_b;
wire       top_obj = obj_v & ~chr_b[7];
reg        is_obj;
reg  [7:0] pen;
reg  [4:0] ink;
reg  [7:0] red_lo, green;

always @(*) begin
	if (ski) case (div)
		3'd2:    prom_a = is_obj ? 12'h140 + {4'd0, pen} : 12'h040 + {4'd0, pen};
		3'd4:    prom_a = {7'd0, ink};
		default: prom_a = {7'd1, ink};
	endcase
	else case (div)
		3'd2:    prom_a = {4'd0, pen};
		3'd3:    prom_a = {4'd1, pen};
		default: prom_a = {4'd2, pen};
	endcase
end

// 2k, 1k, 500 and 250 ohm on the schematic, made from networks of 1k. Each step is the same.
function [7:0] level4(input [3:0] c);
	level4 = {c, c};
endfunction

always @(posedge clk) begin
	if (div == 3'd1) begin is_obj <= top_obj; pen <= top_obj ? obj_b : {1'b0, chr_b[6:0]}; end
	if (div == 3'd3) begin ink <= {is_obj, prom_q[3:0]}; if (!ski) red_lo <= prom_q; end
	if (div == 3'd4 && !ski) green  <= prom_q;
	if (div == 3'd5 &&  ski) red_lo <= prom_q;
	if (div == 3'd6) rgb <= ski ? {red_lo[5:1], red_lo[5:3], prom_q[2:0], red_lo[7:6], prom_q[2:0], prom_q[7:3], prom_q[7:5]}
	                            : {level4(red_lo[3:0]), level4(green[3:0]), level4(prom_q[3:0])};
end

endmodule
