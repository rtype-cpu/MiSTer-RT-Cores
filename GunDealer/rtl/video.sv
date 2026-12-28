//============================================================================
//  Gun Dealer picture: two layers of tiles, no sprites
//
//  Background: 32 x 32 tiles of 8 x 8, does not move. Foreground: 64 x 32 tiles
//  of 16 x 16, scrolls, colour 15 is transparent. 512 colours of 15 bits.
//  Both layers are looked up again for every pixel (8 clocks).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [7:0] x,             // changes with ce_pix
	input       [7:0] y,
	input             flip,
	input       [9:0] scroll_x,
	input       [8:0] scroll_y,

	// processor
	input      [11:0] a,
	input       [7:0] din,
	input             pal_we,        // c400-c7ff
	input             bg_we,         // c800-cfff
	input             fg_we,         // d000-dfff
	output      [7:0] pal_q,
	output      [7:0] bg_q,
	output      [7:0] fg_q,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	output reg [14:0] rgb            // two ce_pix after x and y
);

reg [7:0] px, py;
reg [9:0] fx;
reg [8:0] fy;
always @(posedge clk) if (ce_pix) begin
	px <= x ^ {8{flip}};
	py <= y ^ {8{flip}};
	fx <= {2'd0, x ^ {8{flip}}} + scroll_x;
	fy <= {1'd0, y ^ {8{flip}}} + scroll_y;
end

// tile memory: even bytes are the number, odd bytes the rest of it and the colour
wire [15:0] bg_t, fg_t;
wire  [7:0] bg_q0, bg_q1, fg_q0, fg_q1;
reg         a0;
always @(posedge clk) a0 <= a[0];
assign bg_q = a0 ? bg_q1 : bg_q0;
assign fg_q = a0 ? fg_q1 : fg_q0;
wire  [9:0] bg_i = {px[7:3], py[7:3]};
wire [10:0] fg_i = {fy[8], fx[9:4], fy[7:4]};
dpram #(10) bg_ram0 (.clk(clk), .a_addr(a[10:1]), .a_din(din), .a_we(bg_we & ~a[0]), .a_dout(bg_q0), .b_addr(bg_i), .b_dout(bg_t[7:0]));
dpram #(10) bg_ram1 (.clk(clk), .a_addr(a[10:1]), .a_din(din), .a_we(bg_we &  a[0]), .a_dout(bg_q1), .b_addr(bg_i), .b_dout(bg_t[15:8]));
dpram #(11) fg_ram0 (.clk(clk), .a_addr(a[11:1]), .a_din(din), .a_we(fg_we & ~a[0]), .a_dout(fg_q0), .b_addr(fg_i), .b_dout(fg_t[7:0]));
dpram #(11) fg_ram1 (.clk(clk), .a_addr(a[11:1]), .a_din(din), .a_we(fg_we &  a[0]), .a_dout(fg_q1), .b_addr(fg_i), .b_dout(fg_t[15:8]));

// tile ROMs: two pixels in a byte, the left one in the high half
wire [7:0] bg_d, fg_d;
rom #(16) bg_rom (.clk(clk), .we(rom_wr && rom_addr[17:16] == 2'd1), .waddr(rom_addr[15:0]), .din(rom_data),
	.addr({bg_t[10:0], py[2:0], px[2:1]}), .dout(bg_d));
rom #(17) fg_rom (.clk(clk), .we(rom_wr && rom_addr[17]), .waddr(rom_addr[16:0]), .din(rom_data),
	.addr({fg_t[9:0], fx[3], fy[3:0], fx[2:1]}), .dout(fg_d));

wire [3:0] bg_p = px[0] ? bg_d[3:0] : bg_d[7:4];
wire [3:0] fg_p = fx[0] ? fg_d[3:0] : fg_d[7:4];

reg  [8:0] color;
always @(posedge clk) color <= (fg_p != 4'hF) ? {1'b1, fg_t[15:12], fg_p} : {1'b0, bg_t[15:12], bg_p};

// palette: RRRRGGGG BBBBrgbx, the small letters are the lowest bits
wire [15:0] c;
wire  [7:0] pal_q0, pal_q1;
assign pal_q = a0 ? pal_q1 : pal_q0;
dpram #(9) pal_ram0 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(pal_we & ~a[0]), .a_dout(pal_q0), .b_addr(color), .b_dout(c[15:8]));
dpram #(9) pal_ram1 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(pal_we &  a[0]), .a_dout(pal_q1), .b_addr(color), .b_dout(c[7:0]));

always @(posedge clk) if (ce_pix) rgb <= {c[15:12], c[3], c[11:8], c[2], c[7:4], c[1]};

endmodule
