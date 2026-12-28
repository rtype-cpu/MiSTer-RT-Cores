//============================================================================
//  Blitter: copies a rectangle from the picture ROMs to the frame buffer
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Registers: 0,1 source (in words), 2 x, 3 y, 4 width-1, 5 height-1 and start,
// 6 direction, flip and picture on. A ROM byte makes 2 dots of 4 bits. The lookup
// table turns each into a palette number, 0xff = no dot.
module blitter
(
	input             clk,
	input             reset,
	input             run,          // 0: pause
	input             instant,      // for tests: draws as fast as it can
	input             leap,         // for tests: this clock counts for four
	input             fast,         // 0.4 us for each byte in place of 2.5 us

	input             wr,           // one clock
	input       [2:0] addr,
	input       [7:0] din,
	input       [3:0] bank,         // of 128 Kbyte
	input       [7:0] scroll,
	input       [6:0] table_no,

	output     [10:0] clut_addr,
	input       [7:0] clut_q,

	output            busy,
	output reg        flip = 0,
	output reg        show = 0,

	output reg        rom_rd = 0,
	output     [19:0] rom_addr,     // word
	input      [15:0] rom_q,
	input             rom_ok,

	output     [15:0] fb_addr,      // y, x/2
	output reg [15:0] fb_din,       // left dot in the high half
	output reg        fb_we = 0,
	input      [15:0] fb_q
);

reg [15:0] src = 0;
reg  [7:0] dst_x = 0, dst_y = 0, size_x = 0;
reg       dir_x = 0, dir_y = 0;

reg        back_x, back_y;
reg  [6:0] tab;
reg [20:0] a;                       // byte
reg  [7:0] x, y, x0, cx, cy, nx;    // position, first x, bytes and lines left
reg [15:0] word;

localparam [2:0] IDLE = 0, FETCH = 1, PACE = 2, READ = 3, MAKE = 4, NEXT = 5, COPY = 6;
reg  [2:0] st = IDLE;

// time the board needs: unit clocks for each byte
wire [6:0] unit = fast ? 7'd15 : 7'd99;
reg  [6:0] pace = 0;
wire [6:0] pace_next = pace + (leap ? 7'd4 : 7'd1);
reg  [2:0] due = 0;                 // bytes that may be drawn
reg  [7:0] tx, ty;
reg        timing = 0;

assign busy = timing | (st != IDLE);
assign rom_addr = a[20:1];
assign fb_addr = {y, x};

wire [7:0] b = a[0] ? word[15:8] : word[7:0];

// The 16 entries of the table are copied first: the program may write the next
// table while this rectangle is drawn.
reg  [7:0] clut[0:15];
reg  [4:0] n;
assign clut_addr = {tab, n[3:0]};
wire [7:0] clut1 = clut[back_x ? b[3:0] : b[7:4]];
wire [7:0] clut2 = clut[back_x ? b[7:4] : b[3:0]];

wire start = wr && addr == 3'd5;

always @(posedge clk) begin
	fb_we <= 0;
	if (st == PACE && due != 0 && run) due <= due - 1'd1;

	if (timing & run) begin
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

	if (run || st == FETCH) case (st)  // a word from the memory comes also in a pause
	COPY: begin
		n <= n + 1'd1;
		if (n != 0) clut[n[3:0] - 4'd1] <= clut_q;
		if (n == 5'd16) st <= FETCH;
	end
	FETCH: begin
		rom_rd <= ~rom_ok;
		if (rom_ok) begin word <= rom_q; st <= instant ? READ : PACE; end
	end
	PACE: if (due != 0) st <= READ;
	READ: st <= MAKE;
	MAKE: begin
		fb_din <= fb_q;
		if (clut1 != 8'hff) fb_din[15:8] <= clut1;
		if (clut2 != 8'hff) fb_din[7:0]  <= clut2;
		fb_we <= 1;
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
		back_x <= dir_x; back_y <= dir_y;
		tab <= table_no;
		a  <= {bank, src, 1'b0};
		x  <= dst_x + size_x; x0 <= dst_x + size_x;
		y  <= dst_y + din + scroll;
		nx <= size_x ^ {8{dir_x}}; cx <= size_x ^ {8{dir_x}}; tx <= size_x ^ {8{dir_x}};
		cy <= din ^ {8{dir_y}}; ty <= din ^ {8{dir_y}};
		timing <= 1; pace <= 0; due <= 0; rom_rd <= 0;
		st <= COPY; n <= 0;
	end

	if (reset) begin
		st <= IDLE; timing <= 0; rom_rd <= 0; fb_we <= 0;
		dst_x <= 0; dst_y <= 0; size_x <= 0; src <= 0;
		dir_x <= 0; dir_y <= 0; flip <= 0; show <= 0;
	end
end

endmodule
