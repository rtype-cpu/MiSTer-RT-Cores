//============================================================================
//  Merit CRT-200 video: 64 x 32 characters of 8 x 8 dots, 1024 palette entries
//
//  Every character has 7 colour bits and, for all 8 colours it can show, its
//  own palette entries. The CPU reaches these through the colour memory: an
//  access to F800 + n uses the palette of the character at n.
//
//  The character ROMs hold each character a second time turned by 180 degrees
//  (lines 8-15). The board turns the picture for the second player of a table
//  by reading the memory backwards and taking these.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module trivia_video
(
	input             clk,         // 40 MHz
	input             ce_pix,      // 10 MHz
	input             init,

	input             rom_wr,      // u39, u38, u37, u40
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input      [10:0] cpu_a,
	input       [7:0] cpu_do,
	input             crtc_wr, attr_wr, vram_wr, pal_wr,    // one clk long, pal_wr at least 2 clk after the address
	output      [7:0] attr_q, vram_q,
	output      [3:0] pal_q,

	input             turned,      // turn the picture
	input             osd_flip,
	input             blank,

	input             longer,      // 79 characters in a line, not 77: 15.82 kHz, not 16.23

	output            mark,        // one clk long, once a picture, while it is dark
	output            irq,         // vertical sync of the 6845
	output reg [23:0] rgb = 0,
	output reg        hblank = 1, vblank = 1,
	output reg        hsync = 0, vsync = 0,
	input       [3:0] h_adj,       // entry of the menu: 0 to 4, -8 to -1, in steps of 4 dots
	input       [3:0] v_adj        // entry of the menu: 0 to 3, -6 to -1, in lines
);

reg  [2:0] dot = 0;
always @(posedge clk) if (ce_pix) dot <= dot + 1'd1;
wire ce_char = ce_pix && (dot == 7);

wire [13:0] ma;
wire  [4:0] ra;
wire        hde, vde, vs;
wire  [8:0] line;
wire  [7:0] hcc;
crtc crtc
(
	.clk(clk), .ce_char(ce_char), .init(init), .longer(longer_r),
	.wr(crtc_wr), .rs(cpu_a[0]), .din(cpu_do),
	.ma(ma), .ra(ra), .hde(hde), .vde(vde), .vs(vs), .line(line), .hcc(hcc)
);
assign irq = vs;
assign mark = ce_char && (line == 9'd257) && (hcc == 8'd20);

// The menu's settings change between two pictures, those for the sync pulses far away from every pulse
reg       longer_r = 1, flip_r = 0;
reg [3:0] h_r = 0, v_r = 0;
always @(posedge clk) begin
	if (ce_char && line == 9'd200 && hcc == 8'd20) begin longer_r <= longer; h_r <= h_adj; v_r <= v_adj; end
	if (mark) flip_r <= osd_flip;
end
wire flip = turned ^ flip_r;

// characters and colours
wire [10:0] va = ma[10:0] ^ {11{flip}};
wire  [7:0] code, attr;
dpram #(11, 8) vram(.clk(clk), .a_addr(cpu_a), .a_din(cpu_do), .a_we(vram_wr), .a_dout(vram_q), .b_addr(va), .b_dout(code));
dpram #(11, 8) aram(.clk(clk), .a_addr(cpu_a), .a_din(cpu_do), .a_we(attr_wr), .a_dout(attr_q), .b_addr(va), .b_dout(attr));

wire [12:0] ca = {attr[7], code, ra[3] ^ flip, ra[2:0]};
wire  [7:0] d39, d38, d37, d40;
dpram #(13, 8) u39(.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:13] == 0), .a_dout(), .b_addr(ca), .b_dout(d39));
dpram #(13, 8) u38(.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:13] == 1), .a_dout(), .b_addr(ca), .b_dout(d38));
dpram #(13, 8) u37(.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:13] == 2), .a_dout(), .b_addr(ca), .b_dout(d37));
dpram #(13, 8) u40(.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:13] == 3), .a_dout(), .b_addr(ca), .b_dout(d40));

// Memory and ROM are read during the 8 dots of a character, shown during the next 8
reg  [7:0] s2 = 0, s1 = 0, s0 = 0;
reg  [6:0] col = 0;
always @(posedge clk) if (ce_pix) begin
	{s2, s1, s0} <= {s2[6:0], 1'b0, s1[6:0], 1'b0, s0[6:0], 1'b0};
	if (dot == 7) begin
		col <= attr[6:0];
		{s2, s1, s0} <= attr[6] ? {d40, 16'hFFFF} : {d39, d38, d37};
	end
end

wire [3:0] pen;
dpram #(10, 4) palette
(
	.clk(clk),
	.a_addr({attr_q[6:0], cpu_a[2:0]}), .a_din(cpu_do[3:0]), .a_we(pal_wr), .a_dout(pal_q),
	.b_addr({col, s2[7], s1[7], s0[7]}), .b_dout(pen)
);

// Bits 0-2 are red, green and blue, bit 3 makes them brighter
wire [7:0] level = pen[3] ? 8'd255 : 8'd127;

// The picture is one character behind the 6845. The place of the sync pulses is the core's own and stays
// the same for a turned picture; the program moves the board's pulses by 1 character and 16 lines then.
reg        hde_c = 0, vde_c = 0;
wire [8:0] h     = {hcc, dot[2]};                        // 0-153 or 0-157 in steps of 4 dots, picture from 2 to 129
// The menu has only the places where both pulses are whole and outside the picture
wire [8:0] h_menu = (h_r <= 4) ? 9'(h_r) : (h_r <= 12) ? 9'(h_r) - 9'd13 : 9'd0;
wire [8:0] v_menu = (v_r <= 3) ? 9'(v_r) : (v_r <= 9)  ? 9'(v_r) - 9'd10 : 9'd0;
wire [8:0] hs_at = (longer_r ? 9'd136 : 9'd134) - h_menu;
wire [8:0] vs_at = 9'd258 - v_menu;                      // of 268 lines, picture from 0 to 255
always @(posedge clk) if (ce_pix) begin
	if (dot == 7) begin hde_c <= hde; vde_c <= vde; end
	hblank <= ~hde_c;
	vblank <= ~vde_c;
	rgb    <= (hde_c & vde_c & ~blank) ? {{8{pen[0]}} & level, {8{pen[1]}} & level, {8{pen[2]}} & level} : 24'd0;
	hsync  <= (h >= hs_at) && (h < hs_at + 9'd12);       // 4.8 us
	if (h == hs_at) vsync <= (line >= vs_at) && (line < vs_at + 9'd3);
end

endmodule
