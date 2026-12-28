//============================================================================
//  Taito J1100075A picture circuit: timing, tiles, sprites, palette
//
//  Pixel clock 6 MHz, 384 pixels a line, 264 lines: 15.625 kHz, 59.186 Hz.
//  The counters run as on the board: h from 128 to 511, v from 248 to 511.
//    h 128-255   blanking: 16 slots of 8 pixels fetch a sprite each and write it
//                into the line buffer
//    h 256-511   32 slots of 8 pixels fetch a tile each
//  The picture comes out 10 pixels later. The board blanks with the counters and
//  so shows 10 pixels of line 15 and cuts 10 of line 239; here the blanking comes
//  with the picture.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,

	input             flip_h, flip_v,
	input             gfx_bank, pal_bank,

	output reg [10:0] vram_a,         // words: [15:8] even byte, [7:0] odd byte
	input      [15:0] vram_d,         // one clock later

	input             gfx_wr,
	input      [16:0] gfx_waddr,      // 00000 plane 0, 08000 plane 1, 10000 plane 2
	input             prom_wr,        // 000 red, 200 green, 400 blue
	input      [10:0] prom_waddr,
	input       [7:0] rom_data,

	input       [3:0] h_adj,          // signed, moves the picture, 2 pixel steps
	input       [3:0] v_adj,          // signed, 1 line steps

	output reg  [8:0] h = 9'd128,
	output reg  [8:0] v = 9'd248,
	output reg        vbl_start,      // line 240, one clock
	output reg        vbl_end,        // line 16

	output reg [23:0] rgb,
	output reg        hblank = 1, vblank = 1, hsync = 0, vsync = 0
);

////////////////////   TIMING   ////////////////////

wire line_end = (h == 9'd511);
always @(posedge clk) begin
	vbl_start <= 0; vbl_end <= 0;
	if (ce_pix) begin
		h <= line_end ? 9'd128 : h + 1'd1;
		if (line_end) begin
			v <= (v == 9'd511) ? 9'd248 : v + 1'd1;
			vbl_start <= (v == 9'd495);
			vbl_end   <= (v == 9'd271);
		end
	end
end

// moving the sync later moves the picture earlier on the screen
// a new value is taken in the middle of the picture, so no sync pulse is ever cut or doubled
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && h == 9'd384 && v == 9'd400) begin ha <= h_adj; va <= v_adj; end
wire signed [10:0] hs_raw = $signed({2'b00, h}) - 11'sd176 + $signed({{6{ha[3]}}, ha, 1'b0});
wire        [10:0] hs_pos = hs_raw[10] ? hs_raw + 11'd384 : (hs_raw >= 11'sd384) ? hs_raw - 11'd384 : hs_raw;
wire signed [10:0] vs_raw = $signed({2'b00, v}) - 11'sd248 + $signed({{7{va[3]}}, va});
wire        [10:0] vs_pos = vs_raw[10] ? vs_raw + 11'd264 : (vs_raw >= 11'sd264) ? vs_raw - 11'd264 : vs_raw;

always @(posedge clk) if (ce_pix) begin
	hsync <= (hs_pos < 11'd32);
	if (hs_pos == 0) vsync <= (vs_pos < 11'd8);
end

////////////////////   MEMORY ADDRESS   ////////////////////

wire [7:0] hf = h[7:0] ^ {8{flip_h}};
wire [7:0] vf = v[7:0] ^ {8{flip_v}};
always @* vram_a = h[8] ? {1'b0, vf[7:3], hf[7:3]} : {6'b100000, h[6:3], h[2]};

reg [15:0] w0;                        // sprite: X, Y
reg  [7:0] sum;
reg [14:0] gfx_a;
reg  [4:0] col;
always @(posedge clk) if (ce_pix) begin
	if (h[2:0] == 3'd3) begin
		if (h[8]) begin gfx_a <= {gfx_bank, vram_d[10:0], vf[2:0]}; col <= vram_d[15:11]; end
		else begin w0 <= vram_d; sum <= vf + vram_d[7:0]; end
	end
	if (h[2:0] == 3'd5 && !h[8]) begin gfx_a <= {gfx_bank, vram_d[9:0], sum[3:0]}; col <= vram_d[15:11]; end
end

wire [7:0] g0, g1, g2;
rom #(15) rom_p0(.clk(clk), .we(gfx_wr && gfx_waddr[16:15] == 0), .waddr(gfx_waddr[14:0]), .din(rom_data), .addr(gfx_a), .dout(g0));
rom #(15) rom_p1(.clk(clk), .we(gfx_wr && gfx_waddr[16:15] == 1), .waddr(gfx_waddr[14:0]), .din(rom_data), .addr(gfx_a), .dout(g1));
rom #(15) rom_p2(.clk(clk), .we(gfx_wr && gfx_waddr[16:15] == 2), .waddr(gfx_waddr[14:0]), .din(rom_data), .addr(gfx_a), .dout(g2));

////////////////////   SHIFTER   ////////////////////

reg [7:0] s0, s1, s2;
reg [4:0] scol;
reg       rev, spr_on;
reg [7:0] spr_x;
wire [2:0] pen = rev ? {s2[0], s1[0], s0[0]} : {s2[7], s1[7], s0[7]};
always @(posedge clk) if (ce_pix) begin
	if (h[2:0] == 3'd7) begin
		{s2, s1, s0} <= {g2, g1, g0}; scol <= col;
		rev    <= h[8] & flip_h;
		spr_on <= ~h[8] & (sum[7:4] == 4'hF);
		spr_x  <= w0[15:8];
	end
	else begin
		{s2, s1, s0} <= rev ? {1'b0, s2[7:1], 1'b0, s1[7:1], 1'b0, s0[7:1]} : {s2[6:0], 1'b0, s1[6:0], 1'b0, s0[6:0], 1'b0};
		spr_x <= spr_x + 1'd1;
	end
end

////////////////////   LINE BUFFER   ////////////////////

// written at h 136-263, read and cleared at h 264-519
wire       wr_phase = (h >= 9'd136 && h < 9'd264);
wire [7:0] x        = h[7:0] - (h[8] ? 8'd8 : 8'd136);   // h 512-519 is 128-135 of the next line
wire [7:0] rd_a     = x ^ {8{flip_h}};
wire [7:0] lb;
dpram #(8, 8) line_buffer
(
	.clk(clk),
	.a_addr(wr_phase ? spr_x : rd_a), .a_din(wr_phase ? {scol, pen} : 8'd0),
	.a_we(ce_pix & (~wr_phase | (spr_on & (pen != 0)))), .a_dout(),
	.b_addr(rd_a), .b_dout(lb)
);

////////////////////   PALETTE   ////////////////////

reg  [8:0] pal_a;
wire [3:0] pr, pg, pb;
rom #(9, 4) prom_r(.clk(clk), .we(prom_wr && prom_waddr[10:9] == 0), .waddr(prom_waddr[8:0]), .din(rom_data[3:0]), .addr(pal_a), .dout(pr));
rom #(9, 4) prom_g(.clk(clk), .we(prom_wr && prom_waddr[10:9] == 1), .waddr(prom_waddr[8:0]), .din(rom_data[3:0]), .addr(pal_a), .dout(pg));
rom #(9, 4) prom_b(.clk(clk), .we(prom_wr && prom_waddr[10:9] == 2), .waddr(prom_waddr[8:0]), .din(rom_data[3:0]), .addr(pal_a), .dout(pb));

// 2.2K, 1K, 470 and 220 ohms
function [7:0] dac(input [3:0] c);
	dac = (c[0] ? 8'h0E : 8'h00) + (c[1] ? 8'h1F : 8'h00) + (c[2] ? 8'h43 : 8'h00) + (c[3] ? 8'h8F : 8'h00);
endfunction

wire hbl0 = wr_phase;                                    // x = 0 is at h 264
wire vbl0 = (v < 9'd272) || (v > 9'd495);
reg  hbl1, vbl1, vbl_l;
always @(posedge clk) if (ce_pix) begin
	pal_a  <= {pal_bank, (lb[2:0] != 0) ? lb : {scol, pen}};
	hbl1   <= hbl0;
	if (h == 9'd263) vbl_l <= vbl0;                     // the end of a picture line lies in the next line
	vbl1   <= (h == 9'd263) ? vbl0 : vbl_l;
	rgb    <= {dac(pr), dac(pg), dac(pb)};
	hblank <= hbl1; vblank <= vbl1;
end

endmodule
