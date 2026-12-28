//============================================================================
//  Gigas / Free Kick picture: one 32x32 character layer and 64 sprites
//
//  Characters 8x8, 3 bits per pixel, 32 colour sets of 8. Sprites 16x16,
//  3 bits per pixel, colour 0 is transparent, later sprites are in front.
//  Colours come from six 256x4 PROMs: 256 for the characters, 256 for the
//  sprites, 4 bits each for red, green and blue.
//
//  flip_x and flip_y are the board's own flip outputs.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module video
(
	input             clk,          // 8 x pixel clock
	input       [2:0] phase,        // 0-7 inside one pixel
	input       [8:0] h,
	input       [8:0] v,
	input       [1:0] layout,       // 0 Gigas and Omega, 1 Perfect Billiard, 2 Free Kick and Counter Run
	input             flip_x,
	input             flip_y,

	output     [10:0] vram_addr,
	input       [7:0] vram_data,    // all memories answer one clock later
	output      [7:0] sram_addr,
	input       [7:0] sram_data,

	output     [13:0] tile_addr,
	input      [23:0] tile_data,    // three ROMs, first ROM in [7:0]
	output     [13:0] sprite_addr,
	input      [23:0] sprite_data,

	output reg  [8:0] pal_addr,
	input      [11:0] pal_data,     // red, green, blue

	output reg [23:0] rgb           // valid for h at the end of the pixel
);

localparam [1:0] PBILLRD = 2'd1, FREEKICK = 2'd2;

// ---------------------------------------------------------------- characters
wire [7:0] tx = h[7:0] ^ {8{flip_x}};
wire [7:0] ty = v[7:0] ^ {8{flip_y}};

reg [7:0] code;
assign vram_addr = {phase != 0, ty[7:3], tx[7:3]};       // code first, then attributes
assign tile_addr = {vram_data[7:5], code, ty[2:0]};
reg [4:0] tile_color;
always @(posedge clk) begin
	if (phase == 1) code <= vram_data;
	if (phase == 2) tile_color <= vram_data[4:0];
end
wire [2:0] tb = ~tx[2:0];
wire [7:0] tile_rom[3];
assign tile_rom[0] = tile_data[7:0], tile_rom[1] = tile_data[15:8], tile_rom[2] = tile_data[23:16];
wire [2:0] tile_pix = {tile_rom[2][tb], tile_rom[1][tb], tile_rom[0][tb]};

// ---------------------------------------------------------------- sprites
// The sprites of the next line are drawn into one line memory while the other
// one is shown and cleared.

wire       line_start = (h == 0) && (phase == 0);
reg        bank;
reg  [7:0] line;                                         // line being drawn, after flip
reg        line_ok;
wire [8:0] v_next = (v == 9'd262) ? 9'd0 : v + 1'd1;

reg        busy = 0;
reg  [5:0] num;
reg  [4:0] step;
reg  [7:0] sb[3];
assign sram_addr = {num, step[1:0]};

wire [7:0] sy_raw  = (layout == FREEKICK) ? sb[0] : sb[2];
wire [7:0] scode   = (layout == FREEKICK) ? sb[1] : sb[0];
wire [7:0] sattr   = (layout == FREEKICK) ? sb[2] : sb[1];
wire       scode8  = (layout != PBILLRD) & sattr[5];
wire [4:0] scolor  = {(layout != PBILLRD) & sattr[4], sattr[3:0]};
wire       sflip_x = (layout == FREEKICK) & sattr[7];
wire       sflip_y = (layout == FREEKICK) & sattr[6];

// top line of the sprite is 240 - y, 248 - y on Free Kick
wire [9:0] row = {2'b00, line} + {2'b00, sy_raw} - ((layout == FREEKICK) ? 10'd248 : 10'd240);
wire       hit = line_ok && (row[9:4] == 0);

reg  [7:0] sx;
reg  [3:0] col;
wire [3:0] src_col = col ^ {4{sflip_x}};
assign sprite_addr = {scode8, scode, src_col[3], row[3:0] ^ {4{sflip_y}}};

reg        d_en;
reg  [2:0] d_bit;
reg  [8:0] d_x;
always @(posedge clk) begin
	d_en  <= 0;
	d_bit <= ~src_col[2:0];
	d_x   <= {1'b0, sx} + {5'd0, col};

	if (line_start) begin
		bank    <= ~bank;
		line    <= v_next[7:0] ^ {8{flip_y}};
		line_ok <= ~v_next[8];
		busy    <= 1;
		num     <= 0;
		step    <= 0;
	end
	else if (busy) begin
		step <= step + 1'd1;
		if (step >= 5'd1 && step <= 5'd3) sb[step[1:0] - 2'd1] <= sram_data;
		if (step == 5'd4) begin
			sx  <= sram_data;
			col <= 0;
		end
		if (step >= 5'd5) begin
			d_en <= hit;
			col  <= col + 1'd1;
			if (!hit || col == 4'd15) begin
				step <= 0;
				num  <= num + 1'd1;
				if (num == 6'd63) busy <= 0;
			end
		end
	end
end

wire [7:0] sprite_rom[3];
assign sprite_rom[0] = sprite_data[7:0], sprite_rom[1] = sprite_data[15:8], sprite_rom[2] = sprite_data[23:16];
wire [2:0] draw_pix = {sprite_rom[0][d_bit], sprite_rom[2][d_bit], sprite_rom[1][d_bit]};
wire       draw_we  = d_en && !d_x[8] && (draw_pix != 0);
wire [7:0] draw_x   = d_x[7:0] ^ {8{flip_x}};
wire [7:0] draw_d   = {scolor_d, draw_pix};
reg  [4:0] scolor_d;
always @(posedge clk) scolor_d <= scolor;

wire       clear_we = (phase == 3'd6) && !h[8];
wire [7:0] line_q[2];
genvar g;
generate for (g = 0; g < 2; g = g + 1) begin : lines
	wire shown = (bank == g);
	dpram #(8, 8) mem
	(
		.clk(clk),
		.a_addr(shown ? h[7:0] : draw_x), .a_din(shown ? 8'd0 : draw_d), .a_we(shown ? clear_we : draw_we), .a_dout(),
		.b_addr(h[7:0]), .b_dout(line_q[g])
	);
end endgenerate
wire [7:0] sprite_q = line_q[bank];

// ---------------------------------------------------------------- colours
// resistors on the PROM outputs
function automatic [7:0] dac(input [3:0] c);
	return (c[0] ? 8'h0E : 8'h00) + (c[1] ? 8'h1F : 8'h00) + (c[2] ? 8'h43 : 8'h00) + (c[3] ? 8'h8F : 8'h00);
endfunction

always @(posedge clk) begin
	if (phase == 3'd4) pal_addr <= (sprite_q[2:0] != 0) ? {1'b1, sprite_q} : {1'b0, tile_color, tile_pix};
	if (phase == 3'd6) rgb <= {dac(pal_data[11:8]), dac(pal_data[7:4]), dac(pal_data[3:0])};
end

endmodule
