//============================================================================
//  Vampire blitter: draws a list of one bit pictures from ROM into the
//  picture memory that is not shown. There are 512 slots of 8 bytes:
//
//    0,1  address in ROM, bit 15 set: a filled rectangle
//    2    256 - lines          3  32 - bytes for each line
//    4    bit 7 last slot, bit 5 clear: from the last line up
//    5    colour               6  y      7  x
//
//  A line has 32 bytes in ROM. Dots outside the 256 x 256 picture are lost.
//
//  en paces it, and the reads of both memories: one dot each time. The speed of the board is
//  not known. 24 MHz is worked out from its parts: the shift registers behind
//  the ROMs are 74S194, not LS, and 8 dots at 30 MHz (half the oscillator) take
//  267 ns, the cycle time of the ROMs and of the MB8264 memory. The monitor
//  needs one of every five such cycles.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module blitter
(
	input             clk,
	input             en,
	input             reset,

	input             start,        // one clk long
	input       [8:0] first,        // slot
	input       [7:0] base_x, base_y,
	output reg        busy = 0,
	output reg        done = 0,     // one clk long

	output     [11:0] slot_addr,
	input       [7:0] slot_data,
	output     [13:0] rom_addr,
	input       [7:0] rom_data,

	output reg        we = 0,       // one clk long
	output reg [15:0] waddr,        // y, x
	output reg  [3:0] wdata
);

reg  [8:0] slot;
reg  [3:0] n;                   // 0-9: the 8 bytes arrive, then the drawing starts
reg        draw = 0;
reg [15:0] src;                 // of this line
reg  [7:0] lines;               // left, minus 1
reg  [7:0] width;               // dots, minus 1
reg        none, last, down;
reg  [3:0] pen;
reg  [9:0] y;                   // two's complement
reg  [8:0] x0;
reg  [7:0] x;

assign slot_addr = {slot, n[2:0]};
wire [15:0] src_now = src + {11'd0, x[7:3]};
assign rom_addr = src_now[13:0];

// second step: the byte from ROM is there
reg        dot = 0, solid;
reg  [2:0] bit_n;
reg  [9:0] dot_y, dot_x;

always @(posedge clk) begin
	done <= 0;
	we   <= 0;
	if (start) begin
		busy <= 1; draw <= 0; n <= 0; slot <= first; dot <= 0;
	end
	else if (busy && en) begin
		dot <= 0;
		if (!draw) begin
			n <= n + 1'd1;
			case (n)
				4'd1: src[15:8] <= slot_data;
				4'd2: src[7:0]  <= slot_data;
				4'd3: lines     <= ~slot_data;                         // 256 - n - 1
				4'd4: begin width <= {~slot_data[4:0], 3'b111}; none <= |slot_data[7:5]; end
				4'd5: begin last <= slot_data[7]; down <= slot_data[5]; end
				4'd6: pen       <= slot_data[3:0];
				4'd7: y         <= {2'd0, slot_data} + {2'd0, base_y};
				4'd8: begin x0  <= {1'b0, slot_data} + {1'b0, base_x}; x <= 0; draw <= 1; end
				default: ;
			endcase
		end
		else begin
			dot   <= ~none;
			solid <= src[15];
			bit_n <= ~x[2:0];
			dot_y <= y;
			dot_x <= {1'b0, x0} + {2'd0, x};
			x     <= x + 1'd1;
			if (x == width || none) begin
				x     <= 0;
				src[14:0] <= src[14:0] + 15'd32;        // bit 15 tells filled rectangles
				y     <= down ? y + 10'd1 : y - 10'd1;
				lines <= lines - 1'd1;
				if (lines == 0 || none) begin
					draw <= 0; n <= 0; slot <= slot + 1'd1;
					if (last || (&slot)) begin busy <= 0; done <= 1; end
				end
			end
		end
	end
	if (en && dot) begin
		we    <= (solid | rom_data[bit_n]) && dot_y[9:8] == 0 && dot_x[9:8] == 0;
		waddr <= {dot_y[7:0], dot_x[7:0]};
		wdata <= pen;
		if (!busy) dot <= 0;
	end
	if (reset) begin busy <= 0; dot <= 0; done <= 0; end
end

endmodule
