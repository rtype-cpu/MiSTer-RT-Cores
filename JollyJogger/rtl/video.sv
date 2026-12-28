//============================================================================
//  Taito Jolly Jogger board, picture
//
//  - 256 x 256 dots in 8 colours (three planes of 8 KB, one bit per dot)
//  - 32 x 32 characters, every column has its own scroll and colour
//  - 16 sprites of 16 x 16
//  - Frog & Spiders only: 8 bullets, 4 dots wide
//
//  Everything is worked out from the position on the screen (px, py). The
//  menu's Flip Screen turns that position, so the picture is the same in both
//  directions. Works in any number of clocks per dot from 4 upwards.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input             fspider,        // Frog & Spiders: bullets, character bank
	input             osd_flip,

	input       [8:0] h,
	input       [8:0] v,

	input             flip_x,         // register 8FFC bits 0, 1, 2, 5 and 6
	input             flip_y,
	input             pri,            // characters in front of the dots
	input             bank,
	input             dots_off,

	// 0000-0FFF, 1000-1FFF characters   2000-27FF, 2800-2FFF sprites   3000-301F colours
	input             rom_wr,
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	input             attr_wr,        // writes to 9800-98FF, copied here
	input       [7:0] attr_a,
	input       [7:0] attr_d,

	output      [9:0] vram_a,
	input       [7:0] vram_q,
	output     [12:0] dots_a,
	input      [23:0] dots_q,         // planes 2, 1, 0

	output reg [23:0] rgb             // valid one dot after h
);

// ---------------------------------------------------------------- copies of the attribute memory

reg [7:0] scroll[0:31], colour[0:31];
reg [7:0] obj_y[0:15], obj_code[0:15], obj_col[0:15], obj_x[0:15];
reg [7:0] shot_y[0:7], shot_x[0:7];

always @(posedge clk) if (attr_wr) begin
	if (attr_a[7:6] == 2'b00) begin
		if (attr_a[0]) colour[attr_a[5:1]] <= attr_d; else scroll[attr_a[5:1]] <= attr_d;
	end
	if (attr_a[7:6] == 2'b01) case (attr_a[1:0])
		2'd0: obj_y[attr_a[5:2]]    <= attr_d;
		2'd1: obj_code[attr_a[5:2]] <= attr_d;
		2'd2: obj_col[attr_a[5:2]]  <= attr_d;
		2'd3: obj_x[attr_a[5:2]]    <= attr_d;
	endcase
	if (attr_a[7:4] == 4'hA) begin
		if (attr_a[0]) shot_x[attr_a[3:1]] <= attr_d; else shot_y[attr_a[3:1]] <= attr_d;
	end
end

// ---------------------------------------------------------------- characters and dots

wire [7:0] px = h[7:0] ^ {8{osd_flip}};
wire [7:0] py = v[7:0] ^ {8{osd_flip}};

wire [7:0] tx = px ^ {8{flip_x}};
wire [7:0] ty = (py ^ {8{flip_y}}) + scroll[tx[7:3]];
assign vram_a = {ty[7:3], tx[7:3]};

// Bank 1 only has the characters 80-FF, in the third quarter of the ROM.
wire [11:0] char_a = bank ? {2'b10, vram_q[6:0], ty[2:0]} : {1'b0, vram_q, ty[2:0]};
wire  [7:0] char_q0, char_q1;
wire        char_blank = bank & (~vram_q[7] | ~fspider);
wire  [1:0] char_dot = char_blank ? 2'd0 : {char_q1[~tx[2:0]], char_q0[~tx[2:0]]};

wire [7:0] dx = px ^ {8{~flip_x}};
wire [7:0] dy = py ^ {8{~flip_y}};
assign dots_a = {dy, dx[7:3]};
wire [2:0] dot = dots_off ? 3'd0 : {dots_q[{2'd2, dx[2:0]}], dots_q[{2'd1, dx[2:0]}], dots_q[{2'd0, dx[2:0]}]};

// ---------------------------------------------------------------- sprites

// The line that follows is prepared while the beam returns (h 256-383)
wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
reg  [7:0] ly;                     // py of the next line
reg  [4:0] n;                      // sprite, 16 = finished
reg  [4:0] step;
reg  [8:0] ox;                     // screen position of the dot to write, signed
reg  [7:0] row_l0, row_l1;

wire [3:0] i     = n[3:0];
wire [7:0] code  = obj_code[i];
wire [8:0] top   = (flip_y ? {1'b0, obj_y[i]} : 9'd240 - obj_y[i]) + 9'(i < 4'd3);
wire [8:0] row   = {1'b0, ly} - top;
wire       hit   = row[8:4] == 0;
wire       rev_x = code[6] ^ flip_x;
wire       rev_y = code[7] ^ flip_y;
wire [3:0] sy    = row[3:0] ^ {4{rev_y}};
wire [8:0] left  = flip_x ? 9'd239 - obj_x[i] : obj_x[i] + 9'd1;

// step 0 decides, steps 1 and 9 fetch 8 dots, which are written in steps 2-9 and 10-17
wire  [3:0] sx_fetch = {(step >= 5'd8) ^ rev_x, 3'd0};
wire [10:0] obj_a = {code[5:0], sy[3], sx_fetch[3], sy[2:0]};
wire  [7:0] obj_q0, obj_q1;
wire  [4:0] at    = step - 5'd2;                          // 0-15
wire  [2:0] obj_b = at[2:0] ^ {3{~rev_x}};                // bit 7 is the left dot
wire  [7:0] o0 = (at[2:0] == 0) ? obj_q0 : row_l0;
wire  [7:0] o1 = (at[2:0] == 0) ? obj_q1 : row_l1;
wire  [1:0] obj_dot = {o1[obj_b], o0[obj_b]};
wire        drawing = ~n[4] && (step >= 5'd2) && !row[8:4];

always @(posedge clk) begin
	if (!h[8] || h == 9'd383) begin
		n    <= 0;
		step <= 0;
		ly   <= v_next[7:0] ^ {8{osd_flip}};
	end
	else if (!n[4]) begin
		if (step == 0) begin
			ox <= left;
			if (hit) step <= 5'd1; else n <= n + 1'd1;
		end
		else if (step == 5'd17) begin step <= 0; n <= n + 1'd1; end
		else step <= step + 1'd1;

		if (step >= 5'd2) ox <= ox + 1'd1;
		if (at[2:0] == 0) begin row_l0 <= obj_q0; row_l1 <= obj_q1; end
	end
end

// The line memory is cleared behind the beam. A sprite with a higher number
// is in front.
wire [4:0] line_q;
reg        clear;
reg  [7:0] clear_a;
always @(posedge clk) begin
	clear   <= ce_pix & ~h[8];
	clear_a <= px;
end
wire line_we = drawing && !ox[8] && (obj_dot != 0);
dpram #(8, 5) line
(
	.clk(clk),
	.a_addr(h[8] & ~clear ? ox[7:0] : clear_a), .a_din(h[8] & ~clear ? {obj_col[i][2:0], obj_dot} : 5'd0),
	.a_we(clear | (h[8] & line_we)), .a_dout(),
	.b_addr(px), .b_dout(line_q)
);

// ---------------------------------------------------------------- bullets

// The horizontal position is not turned by the flip bit, only moved.
wire [7:0] shot_on;
genvar k;
generate for (k = 0; k < 8; k = k + 1) begin : shots
	wire [7:0] y = ~shot_y[k] ^ {8{flip_y}};
	wire [7:0] x = ~shot_x[k] + {4'd0, flip_x, 3'd0};
	wire [8:0] d = {1'b0, px} + 9'd4 - {1'b0, x};
	assign shot_on[k] = fspider && (y == py) && (d[8:2] == 0);
end endgenerate
wire shot        = |shot_on;
wire shot_yellow = |shot_on[7:2];          // 0 and 1 are the player's

// ---------------------------------------------------------------- ROMs

wire rom_c0 = rom_wr & (rom_addr[13:12] == 2'd0);
wire rom_c1 = rom_wr & (rom_addr[13:12] == 2'd1);
wire rom_s0 = rom_wr & (rom_addr[13:11] == 3'd4);
wire rom_s1 = rom_wr & (rom_addr[13:11] == 3'd5);
// the first ROM of each pair holds the higher bit
dpram #(12) char_rom1 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_c0), .a_dout(), .b_addr(char_a), .b_dout(char_q1));
dpram #(12) char_rom0 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_c1), .a_dout(), .b_addr(char_a), .b_dout(char_q0));
dpram #(11) obj_rom1  (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_s0), .a_dout(), .b_addr(obj_a),  .b_dout(obj_q1));
dpram #(11) obj_rom0  (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_s1), .a_dout(), .b_addr(obj_a),  .b_dout(obj_q0));

reg [7:0] prom[0:31];
always @(posedge clk) if (rom_wr && rom_addr[13:5] == 9'h180) prom[rom_addr[4:0]] <= rom_data;

// ---------------------------------------------------------------- mixer

// Resistors 1K, 470, 220 for red and green, 470, 220 for blue, as on Galaxian
function [7:0] dac3(input [2:0] b);
	dac3 = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
function [7:0] dac2(input [1:0] b);
	dac2 = (b[0] ? 8'h52 : 8'h00) + (b[1] ? 8'hAD : 8'h00);
endfunction

wire        obj_on   = line_q[1:0] != 0;
wire        use_dot  = ~obj_on & (dot != 0) & (~pri | (char_dot == 0));
wire        use_char = ~obj_on & ~use_dot & (char_dot != 0);
wire  [4:0] pen      = obj_on ? line_q : {colour[tx[7:3]][2:0], char_dot};
wire  [7:0] c        = prom[pen];

always @(posedge clk) if (ce_pix) begin
	if (shot)                    rgb <= shot_yellow ? 24'hFFFF00 : 24'hFFFFFF;
	else if (use_dot)            rgb <= {{8{dot[0]}}, {8{dot[1]}}, {8{dot[2]}}};
	else if (obj_on || use_char) rgb <= {dac3(c[2:0]), dac3(c[5:3]), dac2(c[7:6])};
	else                         rgb <= 24'd0;
end

endmodule
