//============================================================================
//  Blitter: copies a rectangle from the picture ROMs to two frame buffers
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Registers: 0,1 source (in words), 2 x, 3 y, 4 width-1, 5 height-1 and start,
// 6 direction. A ROM byte makes 2 dots of 4 bits; each selects one of the 16
// colours of a table, ff = no dot.
// The program clears layer 1 by filling it with ff while bit 2 of port e0 is 0:
// that bit does for layer 1 what bit 3 does for layer 2. MAME ignores it.
// Layer 1 has fixed rows, layer 2 is drawn and shown with a vertical scroll.
module blitter
(
	input             clk,
	input             reset,
	input             run,          // the time goes on
	input             instant,      // for tests: draws as fast as it can, while the time stands still
	input             leap,         // for tests: this clock counts for four
	input             fast,         // 0.4 us for each byte in place of 2.5 us

	input             wr,           // one clock
	input       [2:0] addr,
	input       [7:0] din,
	input       [3:0] bank,         // port 60
	input       [6:0] table_sel,    // port 40
	input       [7:0] layers,       // port e0: 0 layer 1, 1 layer 2, 2 layer 1 with holes, 3 layer 2 with holes
	input       [7:0] scroll,       // port 70

	output     [10:0] clut_addr1, clut_addr2,
	input       [7:0] clut1, clut2,

	output            busy,         // the program sees this
	output            drawing,
	output reg        flip = 0,
	output reg        show = 0,

	output reg        rom_rd = 0,
	output     [19:0] rom_addr,     // word
	input      [15:0] rom_q,
	input             rom_ok,

	output     [15:0] fb1_addr, fb2_addr,   // y, x/2
	output reg [15:0] fb1_din, fb2_din,     // dot with the even number in the high half
	output reg        fb1_we = 0, fb2_we = 0,
	input      [15:0] fb1_q, fb2_q
);

reg [15:0] src = 0;
reg  [7:0] dst_x = 0, dst_y = 0, size_x = 0;
reg        dir_x = 0, dir_y = 0;

reg        back_x, back_y, on1, on2, holes1, holes2;
reg  [6:0] tab;
reg [20:0] a;                       // byte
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

assign drawing = st != IDLE;
assign busy = timing | drawing;
assign rom_addr = a[20:1];
assign fb1_addr = {y, x};
assign fb2_addr = {y + scroll, x};

wire [7:0] b = a[0] ? word[15:8] : word[7:0];
assign clut_addr1 = {tab, back_x ? b[3:0] : b[7:4]};
assign clut_addr2 = {tab, back_x ? b[7:4] : b[3:0]};

always @(posedge clk) begin
	fb1_we <= 0; fb2_we <= 0;
	if (st == PACE && due != 0) due <= due - 1'd1;

	if (timing & run) begin
		pace <= pace_next;
		if (pace_next > unit) begin
			pace <= pace_next - unit - 1'd1;
			if (st != PACE || due == 0) due <= due + 1'd1;
			tx <= tx - 1'd1;
			if (tx == 0) begin
				tx <= nx; ty <= ty - 1'd1;
				if (ty == 0) timing <= 0;
			end
		end
	end

	case (st)
	FETCH: begin
		rom_rd <= ~rom_ok;
		if (rom_ok) begin word <= rom_q; st <= instant ? READ : PACE; end
	end
	PACE: if (due != 0) st <= READ;
	READ: st <= MAKE;
	MAKE: begin
		fb1_din <= {holes1 && clut1 == 8'hff ? fb1_q[15:8] : clut1, holes1 && clut2 == 8'hff ? fb1_q[7:0] : clut2};
		fb2_din <= {holes2 && clut1 == 8'hff ? fb2_q[15:8] : clut1, holes2 && clut2 == 8'hff ? fb2_q[7:0] : clut2};
		fb1_we <= on1; fb2_we <= on2;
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
		3'd5: begin
			on1 <= layers[0]; on2 <= layers[1]; holes1 <= layers[2] | instant; holes2 <= layers[3]; tab <= table_sel;
			back_x <= dir_x; back_y <= dir_y;
			a  <= {bank, src, 1'b0};
			x  <= dst_x + size_x; x0 <= dst_x + size_x;
			y  <= dst_y + din;
			nx <= size_x ^ {8{dir_x}}; cx <= size_x ^ {8{dir_x}}; tx <= size_x ^ {8{dir_x}};
			cy <= din ^ {8{dir_y}}; ty <= din ^ {8{dir_y}};
			timing <= 1; pace <= 0; due <= 0; rom_rd <= 0;
			st <= FETCH;
		end
		3'd6: begin dir_x <= din[0]; dir_y <= din[1]; flip <= din[2]; show <= ~din[3]; end
		default: ;
	endcase

	if (reset) begin
		st <= IDLE; timing <= 0; rom_rd <= 0; fb1_we <= 0; fb2_we <= 0;
		dst_x <= 0; dst_y <= 0; size_x <= 0; src <= 0;
		dir_x <= 0; dir_y <= 0; flip <= 0; show <= 0;
	end
end

endmodule
