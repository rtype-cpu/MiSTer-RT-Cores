//============================================================================
//  Sprites: 16 x 16, drawn into a line buffer one line ahead
//
//  Four bytes each: line, code and flips, colour, column. The first sprite of
//  the list lies on top, so the list is drawn from its end.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sprites
(
	input             clk,
	input             lasso,          // 32 sprites, not 64
	input             start,          // one clock, start of a line
	input       [8:0] v,
	input             flip_x, flip_y,
	input       [1:0] bank,

	output      [7:0] ram_addr,
	input       [7:0] ram_q,
	output     [13:0] rom_addr,
	input      [23:0] rom_q,          // three planes, the first is the high bit

	input       [7:0] rd_x,
	input             rd_clear,       // empties the dot after it was read
	output      [6:0] rd_pen          // colour, then 0 where there is none
);

reg  [5:0] n = 0;
reg  [2:0] st = 7;                    // 0-4 read the four bytes, 5 draw, 7 done
reg  [4:0] c = 0;
reg  [7:0] y, attr, x;
reg  [3:0] color;

wire [7:0] line = v[7:0] + 8'd1;
wire [7:0] row  = line - (flip_y ? y : 8'd240 - y);
wire [3:0] sy   = row[3:0] ^ {4{attr[7] ^ flip_y}};
wire [3:0] sx   = c[3:0]   ^ {4{attr[6] ^ flip_x}};

assign ram_addr = {n, st[1:0]};
assign rom_addr = {bank, 1'b1, attr[5:0], sy[3], sx[3], sy[2:0]};

// the ROM answers one clock later
reg        put = 0;
reg  [7:0] px;
reg  [2:0] bit_no;
wire [2:0] pen = {rom_q[{2'd2, bit_no}], rom_q[{2'd1, bit_no}], rom_q[{2'd0, bit_no}]};

always @(posedge clk) begin
	put <= st == 5 && !c[4];
	px  <= x + {4'd0, c[3:0]};
	bit_no <= ~sx[2:0];
	case (st)
		0: st <= 1;
		1: begin y <= ram_q; st <= 2; end
		2: begin
			attr <= ram_q; st <= 3;
			if (row[7:4] != 0) begin n <= n - 1'd1; st <= n == 0 ? 3'd7 : 3'd0; end
		end
		3: begin color <= ram_q[3:0]; st <= 4; end
		4: begin x <= flip_x ? 8'd240 - ram_q : ram_q; c <= 0; st <= 5; end
		5: begin
			c <= c + 1'd1;
			if (c[4]) begin n <= n - 1'd1; st <= n == 0 ? 3'd7 : 3'd0; end
		end
		default: ;
	endcase
	if (start) begin n <= lasso ? 6'd31 : 6'd63; st <= 0; put <= 0; end
end

dpram2 #(9, 7) line_buffer
(
	.clk(clk),
	.a_addr({~v[0], px}), .a_din({color, pen}), .a_we(put && pen != 0), .a_dout(),
	.b_addr({v[0], rd_x}), .b_din(7'd0), .b_we(rd_clear), .b_dout(rd_pen)
);

endmodule
