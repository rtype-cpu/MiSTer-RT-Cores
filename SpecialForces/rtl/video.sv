//============================================================================
//  Picture of the Donkey Kong video board with the changes of the conversion:
//  32 x 32 characters of 8 x 8 dots, and 16 x 16 objects, at most 16 on a line.
//
//  At the start of each line the line is drawn into a line memory, first the
//  characters, then the objects in the order of their memory. It is shown
//  while the next line is drawn.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input             line_start,
	input       [8:0] h, v,

	input             flip,          // flip-flop of the board
	input             turn,          // added: the whole picture turned by 180 degrees
	input             obj_bank,
	input       [1:0] pal_bank,

	output      [9:0] vram_a,
	input       [7:0] vram_q,
	output      [9:0] obj_a,
	input       [7:0] obj_q,

	input             rom_wr,        // 4000 characters, 5000 objects, 9000 colours
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output reg  [7:0] pen,           // for the simulation
	output reg [23:0] rgb
);

// ---------------------------------------------------------------- memories

wire sel_chr = rom_addr[15:12] == 4'h4;
wire sel_obj = rom_addr[15:12] >= 4'h5 && rom_addr[15:12] <= 4'h8;
wire sel_pal = rom_addr[15:12] == 4'h9;
wire [13:0] obj_load = rom_addr[13:0] - 14'h1000;

wire [10:0] chr_a;
wire [12:0] pat_a;
wire  [7:0] chr_q[0:1], pat_q[0:1];
wire  [7:0] col_a, pen_a;
wire  [3:0] col_q, pal_lo, pal_hi;
generate
	genvar p;
	for (p = 0; p < 2; p = p + 1) begin : planes
		dpram #(11) chr (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr & sel_chr & rom_addr[11] == p), .a_dout(), .b_addr(chr_a), .b_dout(chr_q[p]));
		dpram #(13) pat (.clk(clk), .a_addr(obj_load[12:0]), .a_din(rom_data), .a_we(rom_wr & sel_obj & obj_load[13] == p), .a_dout(), .b_addr(pat_a), .b_dout(pat_q[p]));
	end
endgenerate
dpram #(8, 4) prom_2e (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(rom_wr & sel_pal & rom_addr[9:8] == 0), .a_dout(), .b_addr(pen_a), .b_dout(pal_lo));
dpram #(8, 4) prom_2f (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(rom_wr & sel_pal & rom_addr[9:8] == 1), .a_dout(), .b_addr(pen_a), .b_dout(pal_hi));
dpram #(8, 4) prom_2n (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(rom_wr & sel_pal & rom_addr[9:8] == 2), .a_dout(), .b_addr(col_a), .b_dout(col_q));

// ---------------------------------------------------------------- drawing

localparam [2:0] IDLE = 0, CHARS = 1, OY = 2, OTEST = 3, OCODE = 4, OATTR = 5, OX = 6, ODRAW = 7;
reg  [2:0] st = IDLE;
reg        go = 0;
wire [7:0] y  = v[7:0] ^ {8{turn}};
reg  [8:0] x;                                  // characters: dot, objects: dot of the object
wire [7:0] tx = x[7:0] ^ {8{flip}};
wire [7:0] ty = y ^ {8{flip}};
reg        x1_on, x2_on;                       // the two reads behind the counter
reg  [7:0] x1, x2;
reg  [3:0] col2;

assign vram_a = {ty[7:3], tx[7:3]};
assign col_a  = {ty[7:5], tx[7:3]};
assign chr_a  = {vram_q, ty[2:0]};
wire [2:0] cbit = ~(x2[2:0] ^ {3{flip}});

reg  [6:0] n;                                  // object
reg  [1:0] nb;
reg  [4:0] found;
reg  [7:0] code, attr, dx;
reg  [3:0] row;
wire [7:0] near = flip ? obj_q + 8'hF8 - y : obj_q + 8'hF9 + y;   // Fx: the line meets the object, in its row x
wire       hit  = &near[7:4] && !found[4];
assign obj_a = {obj_bank, n, nb};
wire [3:0] sx = x[3:0] ^ {4{attr[7] ^ flip}};  // dot of the pattern
assign pat_a = {sx[3], attr[4], code[6:0], row ^ {4{code[7]}}};
reg        d1_on;
reg  [7:0] d1_at;
reg  [2:0] d1_bit;
wire [1:0] opix = {pat_q[1][d1_bit], pat_q[0][d1_bit]};

wire       lb_we = x2_on | (d1_on & |opix);
wire [7:0] lb_x  = x2_on ? x2 : d1_at;
wire [7:0] lb_d  = x2_on ? {pal_bank, col2, chr_q[1][cbit], chr_q[0][cbit]} : {pal_bank, attr[3:0], opix};

always @(posedge clk) begin
	go    <= line_start;
	x1_on <= 0; x2_on <= x1_on; x2 <= x1; col2 <= col_q;
	d1_on <= 0;
	case (st)
		CHARS: begin
			x1_on <= !x[8]; x1 <= x[7:0]; x <= x + 1'd1;
			if (x == 9'd258) begin st <= OY; n <= 0; nb <= 0; found <= 0; end
		end
		OY:    st <= OTEST;
		OTEST: begin
			row <= near[3:0];
			if (hit) begin found <= found + 1'd1; nb <= 1; st <= OCODE; end
			else if (&n) st <= IDLE;
			else begin n <= n + 1'd1; st <= OY; end
		end
		// each byte arrives one clock after its address
		OCODE: begin nb <= nb + 1'd1; x <= x + 1'd1; if (nb == 2'd2) begin code <= obj_q; st <= OATTR; end end
		OATTR: begin attr <= obj_q; st <= OX; end
		OX:    begin dx <= flip ? 8'd8 - obj_q - 8'd16 : obj_q + 8'hF8; x <= 0; st <= ODRAW; end
		ODRAW: begin
			d1_on <= 1; d1_at <= dx + x[7:0]; d1_bit <= ~sx[2:0]; x <= x + 1'd1;
			if (x[3:0] == 4'd15) begin
				nb <= 0; n <= n + 1'd1; st <= &n ? IDLE : OY;
			end
		end
		default: ;
	endcase
	if (go) begin x <= 0; st <= (v >= 9'd16 && v < 9'd240) ? CHARS : IDLE; end
end

dpram #(9) line_mem
(
	.clk(clk), .a_addr({v[0], lb_x}), .a_din(lb_d), .a_we(lb_we), .a_dout(),
	.b_addr({~v[0], h[7:0] ^ {8{turn}}}), .b_dout(pen_a)
);

// ---------------------------------------------------------------- colours

// Resistors 1k, 470 and 220 ohm for red and green, 470 and 220 for blue, then
// an inverting amplifier for each. Dot 0 of every colour is real black.
function [7:0] level3(input [2:0] b);
	case (b)
		0: level3 = 8'd251; 1: level3 = 8'd220; 2: level3 = 8'd186; 3: level3 = 8'd155;
		4: level3 = 8'd114; 5: level3 = 8'd79;  6: level3 = 8'd40;  7: level3 = 8'd0;
	endcase
endfunction
function [7:0] level2(input [1:0] b);
	case (b)
		0: level2 = 8'd255; 1: level2 = 8'd240; 2: level2 = 8'd152; 3: level2 = 8'd0;
	endcase
endfunction
reg [7:0] pen_d;
always @(posedge clk) begin
	pen_d <= pen_a;
	if (ce_pix) begin
		pen <= pen_d;
		rgb <= (pen_d[1:0] == 0) ? 24'd0 : {level3(pal_hi[3:1]), level3({pal_hi[0], pal_lo[3:2]}), level2(pal_lo[1:0])};
	end
end

endmodule
