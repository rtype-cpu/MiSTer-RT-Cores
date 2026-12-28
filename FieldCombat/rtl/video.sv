//============================================================================
//  Field Combat video: a background of 8192 x 512 pixels from a map in ROM, 64
//  sprites of 16 x 16, 32 or 64 pixels, and 64 x 32 fixed characters on top.
//
//  Everything is named the way the monitor scans. The player sees the picture
//  turned by 90 degrees.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,      // one of 8 clocks

	input       [8:0] h,
	input       [7:0] v,
	input             line_end,
	input             flip,        // added: the whole picture by 180 degrees

	// e800
	input             turned,      // player 2 in a cocktail table
	input       [1:0] char_pal,
	input             char_bank,
	input       [1:0] spr_bank,
	input      [12:0] scroll_x,
	input       [7:0] scroll_y,

	// processor
	input      [10:0] a,
	input       [7:0] din,
	input             vram_we,     // d000-d7ff
	input             obj_we,      // d800-d8ff
	output      [7:0] vram_q,
	output      [7:0] obj_q,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	output reg  [7:0] color        // palette PROM output: BBGGGRRR, one pixel after h
);

// place in the picture, and the same after the turn for player 2
wire [8:0] px = h  ^ {9{flip}};
wire [7:0] py = v  ^ {8{flip}};
wire [8:0] hf = px ^ {9{turned}};
wire [7:0] vf = py ^ {8{turned}};

// Pixels are stored in two groups of four bits per byte
function [1:0] pick(input [7:0] d, input [1:0] n);
	pick = {d[{1'b1, n}], d[{1'b0, n}]};
endfunction

////////////////////   CHARACTERS   ////////////////////

wire [7:0] code, char_q, char_c;
dpram #(11) vram (.clk(clk), .a_addr(a), .a_din(din), .a_we(vram_we), .a_dout(vram_q), .b_addr({vf[7:3], hf[8:3]}), .b_dout(code));
rom #(13) char_rom (.clk(clk), .we(rom_wr && rom_addr[17:13] == 5'b10010), .waddr(rom_addr[12:0]), .din(rom_data),
	.addr({char_bank, code[7:4], vf[2:0], code[3:0], hf[2]}), .dout(char_q));
wire [1:0] char_px = pick(char_q, hf[1:0]);
rom #(8) char_prom (.clk(clk), .we(rom_wr && rom_addr[17:8] == 10'h260), .waddr(rom_addr[7:0]), .din(rom_data),
	.addr({char_pal, char_px, code[7:4]}), .dout(char_c));

////////////////////   BACKGROUND   ////////////////////

wire [12:0] bx = {4'd0, hf} + scroll_x + (turned ? 13'd6 : -13'd8);
wire  [8:0] by = {1'b0, vf} + scroll_y;
wire [7:0] tile, tile_q, tile_c;
rom #(14) map_rom (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h7), .waddr(rom_addr[13:0]), .din(rom_data),
	.addr({bx[12], by[8:4], bx[11:4]}), .dout(tile));
rom #(14) tile_rom (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h3), .waddr(rom_addr[13:0]), .din(rom_data),
	.addr({tile[3], tile[7:4], by[3:0], tile[2:0], bx[3:2]}), .dout(tile_q));
rom #(8) tile_prom (.clk(clk), .we(rom_wr && rom_addr[17:8] == 10'h262), .waddr(rom_addr[7:0]), .din(rom_data),
	.addr({2'b00, pick(tile_q, bx[1:0]), tile[7:6], tile[3:2]}), .dout(tile_c));

////////////////////   SPRITES   ////////////////////

// While a line is shown, the next one is put together in the other half of the
// line buffer. The half that was shown is cleared behind the beam. Of two
// sprites in one place the later one in memory is seen.
//
// 0: flip X, flip Y, picture bit 8, height (2), colour (2), X bit 0
// 1: 256 - first line   2: picture   3: first column / 2
reg  [7:0] line;                   // the line that is being put together
reg        half = 0;               // the half that is shown
reg  [5:0] n;
reg  [2:0] st = 3'd7;              // 0-5 read and test, 6 draw, 7 done
reg  [7:0] so, sy, sc;
wire [7:0] obj;
dpram #(8) obj_ram (.clk(clk), .a_addr(a[7:0]), .a_din(din), .a_we(obj_we), .a_dout(obj_q), .b_addr({n, st[1:0]}), .b_dout(obj));

wire       fx = so[7] ^ turned;
wire       fy = so[6] ^ turned;
wire [5:0] last = (so[4:3] == 2'd0) ? 6'd15 : (so[4:3] == 2'd1) ? 6'd31 : 6'd63;
// normal: 256 - y; turned: y + 2 - height
wire signed [9:0] dy = turned ? {2'b00, line} - {2'b00, sy} - 10'd1 + {4'd0, last} : {2'b00, line} + {2'b00, sy} - 10'd256;
reg  [5:0] gy;
reg        hit;

// Helicopters: another of the blocks of 8 pictures
wire [8:0] c0 = {so[5], sc};
reg  [9:0] cc;
always @* begin
	cc = {1'b0, c0};
	if (c0[8] & c0[3]) case (spr_bank)
		2'd0: cc = {2'b10, c0[7:4], 1'b0, c0[2:0]};
		2'd1: cc = {2'b10, c0[7:0]};
		2'd2: cc = {2'b01, c0[7:4], 1'b0, c0[2:0]};
		2'd3: ;
	endcase
	if (so[4:3] == 2'd1) cc[4]   = gy[4];
	if (so[4:3] == 2'd2) cc[5:4] = gy[5:4];
end

wire signed [10:0] left = {2'b00, obj, so[0]} + 11'sd52;
reg  signed [10:0] sx;
reg   [3:0] col;
wire  [3:0] gx = col ^ {4{fx}};
wire [15:0] spr_a = {cc[9:8], cc[3], cc[7:4], gy[3:0], cc[2:0], gx[3:2]};
wire  [7:0] spr_q[0:3];
reg   [1:0] spr_sel;
// 48 KB in three parts of 16 KB
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : spr
	rom #(14) r (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h4 + i[3:0]), .waddr(rom_addr[13:0]), .din(rom_data), .addr(spr_a[13:0]), .dout(spr_q[i]));
end endgenerate
assign spr_q[3] = 8'h00;

reg   [1:0] gx_d;
reg   [4:0] sp_d;
reg  [10:0] px_d;
reg         draw_d = 0;
wire  [1:0] spr_px = pick(spr_q[spr_sel], gx_d);

always @(posedge clk) begin
	draw_d <= 0;
	case (st)
		3'd0: st <= 3'd1;
		3'd1: begin so <= obj; st <= 3'd2; end
		3'd2: begin sy <= obj; st <= 3'd3; end
		3'd3: begin
			sc  <= obj;
			gy  <= dy[5:0] ^ {6{fy}};
			hit <= (dy >= 0) && (dy <= $signed({4'd0, last})) && (so[4:3] != 2'd3);
			st  <= 3'd4;
		end
		3'd4: begin sx <= turned ? 11'sd498 - left : left; col <= 0; st <= 3'd6; end
		3'd6: begin
			gx_d    <= gx[1:0];
			spr_sel <= spr_a[15:14];
			sp_d    <= {c0[8], c0[3], c0[7], so[2:1]};
			px_d    <= sx + $signed({7'd0, col});
			draw_d  <= hit;
			col     <= col + 1'd1;
			if (col == 4'd15 || !hit) begin n <= n + 1'd1; st <= (n == 6'd63) ? 3'd7 : 3'd0; end
		end
		default: ;
	endcase
	// line v ends now and v + 1 begins, so this is the one after that
	if (line_end) begin
		half <= ~half;
		line <= (v + 8'd2) ^ {8{flip}};
		n <= 0;
		st <= 0;
	end
end

wire       draw_we = draw_d && (spr_px != 0) && (px_d[10:9] == 0);

reg  [6:0] lb0[0:511];
reg  [6:0] lb1[0:511];
reg  [6:0] lb0_q, lb1_q;
wire [8:0] a0 = half ? px_d[8:0] : px;
wire [8:0] a1 = half ? px : px_d[8:0];
wire [6:0] d0 = half ? {sp_d, spr_px} : 7'd0;
wire [6:0] d1 = half ? 7'd0 : {sp_d, spr_px};
always @(posedge clk) begin
	if (half ? draw_we : ce_pix) lb0[a0] <= d0;
	lb0_q <= lb0[a0];
end
always @(posedge clk) begin
	if (half ? ce_pix : draw_we) lb1[a1] <= d1;
	lb1_q <= lb1[a1];
end
wire [6:0] spx = half ? lb1_q : lb0_q;
wire [7:0] spr_c;
rom #(8) spr_prom (.clk(clk), .we(rom_wr && rom_addr[17:8] == 10'h261), .waddr(rom_addr[7:0]), .din(rom_data),
	.addr({1'b0, spx[6], spx[1:0], spx[5:2]}), .dout(spr_c));

////////////////////   COLOURS   ////////////////////

wire [4:0] pen = (char_px != 0) ? {1'b1, char_c[3:0]} : (spx[1:0] != 0) ? {1'b1, spr_c[3:0]} : {1'b0, tile_c[3:0]};
wire [7:0] pal_q;
rom #(5) palette (.clk(clk), .we(rom_wr && rom_addr[17:5] == 13'h1318), .waddr(rom_addr[4:0]), .din(rom_data), .addr(pen), .dout(pal_q));

always @(posedge clk) if (ce_pix) color <= pal_q;

endmodule
