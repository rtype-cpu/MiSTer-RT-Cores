//============================================================================
//  Joshi Volleyball: one layer of 32 x 64 tiles that moves along its long side,
//  64 sprites of 16 x 16 or 32 x 32 dots, all with four colours
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module josvolly_video
(
	input             clk,
	input             ce_pix,
	input       [8:0] h, v,
	input             line_end,
	input             as_mame,        // simulation: the state at the start of the blanking is shown, sprites are cut at the edges
	input             snap,           // simulation: take that state
	input             turn,           // whole picture by 180 degrees

	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	// from the processor
	input             vram_w,         // B000-B7FF
	input             tile_w,         // A380-A3FF
	input             xy_w,           // A780-A7FF
	input             attr_w,         // AB80-ABFF
	input      [10:0] cpu_a,
	input       [7:0] cpu_d,
	input       [7:0] scroll,
	input       [1:0] bank,
	input       [1:0] set,
	input             flip,           // turns every tile and sprite in its place

	output reg [11:0] rgb
);

// ---------------------------------------------------------------- memory of the picture

wire [10:0] tm_a;
wire  [7:0] tm_q;
reg   [5:0] n = 0;                   // sprite
reg   [7:0] s_tile, s_set, s_y, s_x, s_attr;
wire  [7:0] x_scroll;
wire  [1:0] x_bank, x_set;
wire        x_flip;

reg [7:0] vmem[0:2047], stile[0:63], sset[0:63], sy[0:63], sx[0:63], sattr[0:63];
always @(posedge clk) begin
	if (vram_w) vmem[cpu_a] <= cpu_d;
	if (tile_w) if (cpu_a[0]) sset[cpu_a[6:1]] <= cpu_d; else stile[cpu_a[6:1]] <= cpu_d;
	if (xy_w)   if (cpu_a[0]) sx[cpu_a[6:1]]   <= cpu_d; else sy[cpu_a[6:1]]    <= cpu_d;
	if (attr_w && !cpu_a[0]) sattr[cpu_a[6:1]] <= cpu_d;
end

`ifdef SIM_FAST
reg [7:0] vmem2[0:2047], stile2[0:63], sset2[0:63], sy2[0:63], sx2[0:63], sattr2[0:63];
reg [12:0] regs2 = 0;
always @(posedge snap) if (as_mame) begin vmem2 = vmem; stile2 = stile; sset2 = sset; sy2 = sy; sx2 = sx; sattr2 = sattr; regs2 = {scroll, bank, set, flip}; end
reg [7:0] tm_r;
always @(posedge clk) begin
	tm_r <= as_mame ? vmem2[tm_a] : vmem[tm_a];
	{s_tile, s_set, s_y, s_x, s_attr} <= as_mame ? {stile2[n], sset2[n], sy2[n], sx2[n], sattr2[n]} : {stile[n], sset[n], sy[n], sx[n], sattr[n]};
end
assign tm_q = tm_r;
assign {x_scroll, x_bank, x_set, x_flip} = as_mame ? regs2 : {scroll, bank, set, flip};
`else
reg [7:0] tm_r;
always @(posedge clk) begin
	tm_r   <= vmem[tm_a];
	s_tile <= stile[n];
	s_set  <= sset[n];
	s_y    <= sy[n];
	s_x    <= sx[n];
	s_attr <= sattr[n];
end
assign tm_q = tm_r;
assign {x_scroll, x_bank, x_set, x_flip} = {scroll, bank, set, flip};
`endif

// ---------------------------------------------------------------- tiles, a new step with every dot

wire [7:0] gx = h[7:0] ^ {8{turn}};
wire [7:0] gy = v[7:0] ^ {8{turn}};
wire [8:0] ty = {1'b0, gy} + {1'b0, x_scroll};
assign tm_a = {ty[8:3], gx[7:3]};

reg  [2:0] x1, y1;
reg  [1:0] x2;
reg  [3:0] c2;
reg  [9:0] code;
wire [7:0] tg_q;
reg [13:0] tg_a;
reg  [7:0] tile_pen;
always @(posedge clk) if (ce_pix) begin
	code <= {x_bank, tm_q};                         // step 1: the tile of this dot
	x1 <= gx[2:0] ^ {3{x_flip}};
	y1 <= ty[2:0] ^ {3{x_flip}};
	tg_a <= {code, x1[2], y1};                      // step 2: tg_q has its four dots
	x2 <= x1[1:0];
	c2 <= code[9:6];
	tile_pen <= {x_set, c2, tg_q[7 - x2], tg_q[3 - x2]};   // step 3
end

dpram #(14) tiles
(
	.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:14] == 3'd5), .a_dout(),
	.b_addr(tg_a), .b_dout(tg_q)
);

// ---------------------------------------------------------------- sprites: drawn during a line for the next one

reg  [8:0] next;                                    // line that is drawn
wire [7:0] line = next[7:0] ^ {8{turn}};
wire       big  = s_tile[7];
wire [7:0] top  = 8'd241 - s_y - {3'd0, big, 4'd0};
wire [7:0] row  = line - top;                       // the board has 8 bits, so sprites come in from the other side
wire       cut  = as_mame && (big ? (s_y > 8'd225 && line >= top) || (s_y <= 8'd225 && line < top)
                                  : (s_y > 8'd241 && line >= top) || (s_y <= 8'd241 && line < top));
wire       hit  = row < (big ? 8'd32 : 8'd16) && s_y != 8'hF1 && !cut;

reg  [1:0] st = 0;
reg        run = 0;
reg  [2:0] g = 0;                                   // group of four dots
reg  [4:0] r;
reg        d_big, d_fx;
reg  [6:0] d_tile;
reg  [5:0] d_set;
reg  [7:0] d_x;
reg  [2:0] pv = 0;                                  // steps after the address
reg  [8:0] px0, px1, px2;
reg  [5:0] set0, set1;
reg        fx0, fx1, big0, big1;
wire       fy = s_attr[0] ^ x_flip;
wire [7:0] sq16, sq32;
wire [7:0] sq = big1 ? sq32 : sq16;
reg [12:0] a16;
reg [13:0] a32;
wire       last = g == (d_big ? 3'd7 : 3'd3);

always @(posedge clk) begin
	pv <= {pv[1:0], 1'b0};
	if (line_end) begin
		next <= v + 9'd2;                              // only 16 to 239 are ever seen
		n <= 0; st <= 0; run <= 1;
	end
	else if (run) case (st)
		2'd0: st <= 2'd1;                               // memory answers
		2'd1: begin
			r <= row[4:0] ^ (fy ? {big, 4'hF} : 5'd0);
			d_big <= big; d_fx <= s_attr[1] ^ x_flip; d_tile <= s_tile[6:0]; d_set <= s_set[5:0]; d_x <= s_x - 8'd56;
			g <= 0;
			if (hit) st <= 2'd2;
			else begin n <= n + 1'd1; st <= 0; if (&n) run <= 0; end
		end
		default: begin
			a16 <= {d_tile, r[3], g[1:0], r[2:0]};
			a32 <= {d_tile[5:0], r[4], g[2], r[3], g[1:0], r[2:0]};
			px0 <= {1'b0, d_x} + {4'd0, d_fx ? (d_big ? ~g : {1'b0, ~g[1:0]}) : g, 2'b00};
			set0 <= d_set; fx0 <= d_fx; big0 <= d_big;
			pv[0] <= 1;
			g <= g + 1'd1;
			if (last) begin n <= n + 1'd1; st <= 0; if (&n) run <= 0; end
		end
	endcase
	px1 <= px0; set1 <= set0; fx1 <= fx0; big1 <= big0;
	px2 <= px1;
end

dpram #(13) sprites16
(
	.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:13] == 4'd7), .a_dout(),
	.b_addr(a16), .b_dout(sq16)
);
dpram #(14) sprites32
(
	.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:14] == 3'd4), .a_dout(),
	.b_addr(a32), .b_dout(sq32)
);

// The table PROM a4.8c gives one of 16 colours to each dot of the 64 sets, 15 is not drawn. Its bits are the other way round.
reg [3:0] table0[0:63], table1[0:63], table2[0:63], table3[0:63];
wire [3:0] rd = {rom_data[0], rom_data[1], rom_data[2], rom_data[3]};
wire       tw = rom_wr && rom_addr[16:8] == 9'h18B;
always @(posedge clk) if (tw) case (rom_addr[1:0])
	2'd0: table0[rom_addr[7:2]] <= rd;
	2'd1: table1[rom_addr[7:2]] <= rd;
	2'd2: table2[rom_addr[7:2]] <= rd;
	2'd3: table3[rom_addr[7:2]] <= rd;
endcase
reg [3:0] t0, t1, t2, t3;
reg [7:0] dots;
reg       fx2;
always @(posedge clk) begin
	t0 <= table0[set1]; t1 <= table1[set1]; t2 <= table2[set1]; t3 <= table3[set1];
	dots <= sq; fx2 <= fx1;
end
reg [15:0] four;                                    // four dots, the first in the low bits
integer i;
reg [1:0] src, val;
always @(*) for (i = 0; i < 4; i = i + 1) begin
	src = fx2 ? 2'd3 - i[1:0] : i[1:0];
	val = {dots[7 - src], dots[3 - src]};
	four[i*4 +: 4] = val == 0 ? t0 : val == 1 ? t1 : val == 2 ? t2 : t3;
end

// Two line memories in four parts each. One is filled, the other shown and cleared.
reg        side = 0;
always @(posedge clk) if (line_end) side <= ~side;
wire [7:0] lx = gx;
reg  [7:0] show_x;
reg        show_c = 0;
wire [4:0] lq[0:3];
generate
	genvar b;
	for (b = 0; b < 4; b = b + 1) begin : parts
		wire [1:0] k  = b[1:0] - px2[1:0];
		wire [8:0] at = px2 + {7'd0, k};
		wire [3:0] c  = four[k*4 +: 4];
		wire       w  = pv[2] && c != 4'hF && !(as_mame && at[8]);
		wire       cl = show_c && show_x[1:0] == b;
		reg  [4:0] m0[0:63], m1[0:63];
		reg  [4:0] q0, q1;
		always @(posedge clk) begin
			if (side ? w : cl) m0[side ? at[7:2] : show_x[7:2]] <= side ? {1'b1, c} : 5'd0;
			if (side ? cl : w) m1[side ? show_x[7:2] : at[7:2]] <= side ? 5'd0 : {1'b1, c};
			q0 <= m0[lx[7:2]];
			q1 <= m1[lx[7:2]];
		end
		assign lq[b] = side ? q1 : q0;
	end
endgenerate
reg [4:0] sp1, sp2, sp3;
always @(posedge clk) begin
	show_c <= 0;
	if (ce_pix) begin
		show_x <= lx; show_c <= !h[8];                  // read, so clear it
		sp1 <= lq[lx[1:0]];
		sp2 <= sp1;
		sp3 <= sp2;
	end
end

// ---------------------------------------------------------------- colours: three PROMs of 256 x 4

wire [7:0] pen = sp3[4] ? {4'h8, sp3[3:0]} : tile_pen;
reg [3:0] red[0:255], green[0:255], blue[0:255];
always @(posedge clk) begin
	if (rom_wr && rom_addr[16:8] == 9'h188) red[rom_addr[7:0]]   <= rom_data[3:0];
	if (rom_wr && rom_addr[16:8] == 9'h189) green[rom_addr[7:0]] <= rom_data[3:0];
	if (rom_wr && rom_addr[16:8] == 9'h18A) blue[rom_addr[7:0]]  <= rom_data[3:0];
	rgb <= {red[pen], green[pen], blue[pen]};
end

endmodule
