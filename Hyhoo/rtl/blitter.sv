//============================================================================
//  Blitter: copies a rectangle from the picture ROMs to the frame buffer
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Registers: 0,1 source (in words), 2 x, 3 y, 4 width-1, 5 height-1 and start,
// 6 direction. A ROM byte makes 2 dots of 16 bits: red 6, green 5, blue 5 bits.
//  lookup mode: 2 dots of 4 bits, each selects one of 16 colours, 0 = no dot
//  direct mode: one colour for both dots, 0xff = no dot. The high bits of the
//  three colours come with the first picture, the low bits with a second one.
module blitter
(
	input             clk,
	input             reset,
	input             run,          // 0 = pause
	input             instant,      // for tests: draws as fast as it can
	input             leap,         // for tests: this clock counts for four
	input             fast,         // 0.4 us for each byte in place of 2.5 us

	input             wr,           // one clock
	input       [2:0] addr,
	input       [7:0] din,
	input       [7:0] romsel,       // port e0
	input             bank4,        // port b0 bit 6
	output reg [15:0] src = 0,

	output      [3:0] clut_addr1, clut_addr2,
	input       [7:0] clut1, clut2,

	output            busy,
	output reg        flip = 0,
	output reg        show = 0,

	output reg        rom_rd = 0,
	output     [20:0] rom_addr,     // word
	input      [15:0] rom_q,
	input             rom_ok,

	output     [15:0] fb_addr,      // y, x/2
	output reg [31:0] fb_din,       // left dot in the high half
	output reg        fb_we = 0,
	input      [31:0] fb_q
);

reg [7:0] dst_x = 0, dst_y = 0, size_x = 0;
reg       dir_x = 0, dir_y = 0;

reg        direct, low_bits, back_x, back_y;
reg [21:0] a;                       // byte
reg  [7:0] x, y, x0, cx, cy, nx;    // position, first x, bytes and lines left
reg [15:0] word;

localparam [2:0] IDLE = 0, FETCH = 1, PACE = 2, READ = 3, MAKE = 4, NEXT = 5;
reg  [2:0] st = IDLE;

// time the board needs: unit clocks for each byte
wire [6:0] unit = fast ? 7'd15 : 7'd99;
reg  [6:0] pace = 0;
wire [6:0] pace_next = pace + (leap ? 7'd4 : 7'd1);
reg  [2:0] due = 0;                 // bytes that may be drawn
reg  [7:0] tx, ty;
reg        timing = 0;

assign busy = timing | (st != IDLE);
assign rom_addr = a[21:1];
assign fb_addr = {y, x};

wire [7:0] b = a[0] ? word[15:8] : word[7:0];
assign clut_addr1 = back_x ? b[3:0] : b[7:4];
assign clut_addr2 = back_x ? b[7:4] : b[3:0];

function [15:0] high(input [7:0] c);
	high = {c[2:0], 3'b000, c[5:3], 2'b00, c[7:6], 3'b000};
endfunction
wire [15:0] low = {3'b000, b[2:0], 3'b000, b[4:3], 2'b00, b[7:5]};

wire start = wr && addr == 3'd5;

always @(posedge clk) begin
	fb_we <= 0;
	if (run && st == PACE && due != 0) due <= due - 1'd1;

	if (run && timing) begin
		pace <= pace_next;
		if (pace_next > unit) begin
			pace <= pace_next - unit - 1'd1; if (st != PACE || due == 0) due <= due + 1'd1;
			tx <= tx - 1'd1;
			if (tx == 0) begin
				tx <= nx; ty <= ty - 1'd1;
				if (ty == 0) timing <= 0;
			end
		end
	end

	if (run || st == FETCH) case (st)
	FETCH: begin
		rom_rd <= ~rom_ok;
		if (rom_ok) begin word <= rom_q; st <= instant ? READ : PACE; end
	end
	PACE: if (due != 0) st <= READ;
	READ: st <= MAKE;
	MAKE: begin
		fb_din <= fb_q;
		if (!direct) begin
			if (clut1 != 0) fb_din[31:16] <= high(~clut1);
			if (clut2 != 0) fb_din[15:0]  <= high(~clut2);
			fb_we <= 1;
		end else if (b != 8'hff) begin
			fb_din <= low_bits ? fb_q | {low, low} : {high(b), high(b)};
			fb_we <= 1;
		end
		st <= NEXT;
	end
	NEXT: begin
		a <= a + 1'd1;
		x <= back_x ? x + 1'd1 : x - 1'd1;
		cx <= cx - 1'd1;
		st <= a[0] ? FETCH : instant ? READ : PACE;
		if (cx == 0) begin
			cx <= nx; x <= x0;
			y <= back_y ? y + 1'd1 : y - 1'd1;
			cy <= cy - 1'd1;
			if (cy == 0) st <= IDLE;
		end
	end
	default: ;
	endcase

	if (wr) case (addr)
		3'd0: src[7:0]  <= din;
		3'd1: src[15:8] <= din;
		3'd2: dst_x <= din;
		3'd3: dst_y <= din;
		3'd4: size_x <= din;
		3'd6: begin dir_x <= din[0]; dir_y <= din[1]; flip <= ~din[2]; show <= ~din[3]; end
		default: ;
	endcase

	if (start) begin
		direct <= romsel[2]; low_bits <= romsel[5];
		back_x <= dir_x; back_y <= dir_y;
		a  <= {bank4, romsel[7:6], romsel[1:0], src, 1'b0};
		x  <= dst_x + size_x; x0 <= dst_x + size_x;
		y  <= dst_y + din;
		nx <= size_x ^ {8{dir_x}}; cx <= size_x ^ {8{dir_x}}; tx <= size_x ^ {8{dir_x}};
		cy <= din ^ {8{dir_y}}; ty <= din ^ {8{dir_y}};
		timing <= 1; pace <= 0; due <= 0; rom_rd <= 0;
		st <= FETCH;
	end

	if (reset) begin
		st <= IDLE; timing <= 0; rom_rd <= 0; fb_we <= 0;
		dst_x <= 0; dst_y <= 0; size_x <= 0; src <= 0;
		dir_x <= 0; dir_y <= 0; flip <= 0; show <= 0;
	end
end

endmodule
