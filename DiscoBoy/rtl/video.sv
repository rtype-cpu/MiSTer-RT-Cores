//============================================================================
//  Disco Boy video: a fixed 64 x 32 layer of 8 x 8 tiles, 48 x 30 of them seen,
//  and 127 sprites of 16 x 16 pixels on top. All pictures are in the SDRAM.
//
//  Everything is named the way the monitor scans. The player sees the picture
//  turned by 90 degrees.
//
//  While a line is shown the next one is fetched: refresh of the SDRAM, 48
//  tiles, then the sprites. A line has 384 slots of 8 clocks; 9 + 48 + 127 x 2
//  are used when every sprite is on the same line.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video #(parameter [8:0] VT = 9'd264, parameter MAME = 0)
(
	input             clk,
	input             ce_pix,      // at least 5 clocks apart

	input       [9:0] h,           // dot that is shown, 384 or more: none
	input       [8:0] v,
	input             line_end,
	input             snap,        // end of the picture: take over the sprite list
	input             flip,
	input       [7:4] bank,        // port 01: 7-6 tiles, 5-4 sprites

	// processor
	input      [11:0] a,
	input       [7:0] din,
	input             pal_bank,
	input             pal_we,      // c000-c7ff
	input             att_we,      // c800-cfff
	input             tile_we,     // d000-dfff
	input             obj_we,      // d000-dfff
	output      [7:0] pal_q, att_q, tile_q, obj_q,

	// SDRAM
	input       [2:0] phase,
	output            rd,
	output            refresh,
	output     [20:0] addr,
	input      [63:0] q,
	input             q_ok,

	output reg [11:0] rgb,         // one pixel after h
	output reg        late = 0     // for the simulation: a line was not finished
);

////////////////////   MEMORIES   ////////////////////

wire [7:0] tile_q0, tile_q1, t_lo, t_hi, t_att, obj_b;
reg        a0;
always @(posedge clk) a0 <= a[0];

wire [7:0] ty;                     // line that is put together
reg  [5:0] col;
wire [10:0] ta = {ty[7:3], col + 6'd8};
dpram #(11) tile_lo (.clk(clk), .a_addr(a[11:1]), .a_din(din), .a_we(tile_we & ~a[0]), .a_dout(tile_q0), .b_addr(ta), .b_dout(t_lo));
dpram #(11) tile_hi (.clk(clk), .a_addr(a[11:1]), .a_din(din), .a_we(tile_we &  a[0]), .a_dout(tile_q1), .b_addr(ta), .b_dout(t_hi));
dpram #(11) att_ram (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(att_we), .a_dout(att_q), .b_addr(ta), .b_dout(t_att));
assign tile_q = a0 ? tile_q1 : tile_q0;

reg  [9:0] dma = 10'h3FF;          // sprite, byte, half
dpram #(12) obj_ram (.clk(clk), .a_addr(a), .a_din(din), .a_we(obj_we), .a_dout(obj_q), .b_addr({dma[9:3], 3'd0, dma[2:1]}), .b_dout(obj_b));

////////////////////   SPRITE LIST   ////////////////////

// The program puts the list in order 20 bytes apart and copies it for the
// hardware (10 bytes further, places counted the other way round) at the start
// of its interrupt. Taking the first form at the interrupt gives the same picture.
//
// 0: picture   1: colour, 9th bit of X, picture bits 10-8   2: Y   3: X
reg [23:0] ob;
reg  [7:4] obank;
reg  [6:0] n;
wire [31:0] o;
wire       dma_on = (dma != 10'h3FF);
rom #(7, 32) list (.clk(clk), .we(dma_on && dma[2:0] == 3'd7), .waddr(dma[9:3]), .din({obj_b, ob}), .addr(n), .dout(o));
always @(posedge clk) begin
	if (dma_on) begin
		dma <= dma + 1'd1;
		if (dma[0]) ob <= {obj_b, ob[23:8]};
	end
	if (snap) dma <= 0;
	if (snap || !MAME) obank <= bank;
end

////////////////////   FETCHING   ////////////////////

localparam [1:0] REFR = 2'd0, TILE = 2'd1, SPRITE = 2'd2, DONE = 2'd3;
reg  [1:0] st = DONE;
reg  [3:0] cnt;
reg        half = 0;               // half of the line buffers that is shown
reg  [8:0] line;                   // before turning
wire       seen = (line >= 9'd8) && (line < 9'd248);
assign ty = line[7:0] ^ {8{flip}};

// tiles
wire [15:0] t = {t_hi, t_lo};
wire        t_bank = MAME ? (t > 16'h2000) : (t[15:13] != 0);
// 32 bytes per tile: a0000 the first 2000 tiles, e0000 the others
wire [15:0] t_unit = t_bank ? {1'b0, bank[7:6], t[12:0]} + 16'h7000 : {3'd0, t[12:0]} + 16'h5000;
wire [20:0] t_addr = {t_unit, ty[2:0], 2'b00};

// sprites: look for the next one on this line, from the last to the first
reg         scan = 0, look = 0, have = 0;
wire  [7:0] dy = ty - o[23:16];
reg  [12:0] s_code;
reg   [3:0] s_row, s_col;
reg   [8:0] s_x;
wire [20:0] s_addr = {1'b0, s_code, s_row, 3'b000};

// the slot under way (n_) and the one before it (m_), whose data come next
reg         n_tile = 0, n_obj = 0, m_tile = 0, m_obj = 0;
reg   [5:0] n_col, m_col;
reg   [6:0] n_att, m_att;
reg   [3:0] n_c, m_c;
reg   [8:0] n_x, m_x;

// fetched, being drawn
reg         f_ok = 0, d_on = 0;
reg  [63:0] f_q, d_q;
reg   [3:0] f_c, d_c, d_n;
reg   [8:0] f_x, d_x;

wire obj_rd = (st == SPRITE) && have && !n_obj && !m_obj && !f_ok;
assign refresh = (st == REFR);
assign rd      = (st == TILE) || obj_rd;
assign addr    = (st == TILE) ? t_addr : s_addr;

always @(posedge clk) begin
	if (phase == 7) begin
		n_tile <= (st == TILE);
		n_obj  <= obj_rd;
		n_col <= col; n_att <= t_att[6:0]; n_c <= s_col; n_x <= s_x;
		m_tile <= n_tile; m_obj <= n_obj; m_col <= n_col; m_att <= n_att; m_c <= n_c; m_x <= n_x;
		case (st)
			REFR: begin cnt <= cnt + 1'd1; if (cnt == 4'd8) begin st <= seen ? TILE : DONE; col <= 0; end end
			TILE: begin col <= col + 1'd1; if (col == 6'd47) begin st <= SPRITE; scan <= 1; look <= 0; n <= 7'd126; end end
			SPRITE: if (obj_rd) have <= 0; else if (!scan && !have && !n_obj && !m_obj && !f_ok && !d_on) st <= DONE;
			default: ;
		endcase
	end

	if (scan) begin
		look <= 1;
		if (look && !(dy[7:4] == 0 && have)) begin
			look <= 0;
			n <= n - 1'd1;
			if (n == 0) scan <= 0;
			if (dy[7:4] == 0) begin
				have   <= 1;
				s_code <= {o[15] ? {1'b0, obank[5:4]} + 3'd1 : 3'd0, o[14:13], o[7:0]};
				s_row  <= dy[3:0];
				s_col  <= o[11:8];
				s_x    <= {o[12], o[31:24]};
			end
		end
	end

	if (d_on) begin
		d_n <= d_n + 1'd1;
		if (d_n == 4'd15) d_on <= 0;
	end
	if (f_ok && (!d_on || d_n == 4'd15)) begin
		f_ok <= 0;
		d_on <= 1; d_n <= 0; d_q <= f_q; d_c <= f_c; d_x <= f_x;
	end
	if (q_ok && m_obj) begin
		m_obj <= 0;
		f_ok <= 1; f_q <= q; f_c <= m_c; f_x <= m_x;
	end

	if (line_end) begin
		late <= (st != DONE);
		half <= ~half;
		line <= (v == VT - 9'd2) ? 9'd0 : (v == VT - 9'd1) ? 9'd1 : v + 9'd2;
		st <= REFR; cnt <= 0;
		scan <= 0; have <= 0;
	end
end

////////////////////   LINE BUFFERS   ////////////////////

wire [8:0] hx = flip ? 9'd383 - h[8:0] : h[8:0];

wire [38:0] b;                     // colour, 4 x 8 pixels
rom #(7, 39) tile_line (.clk(clk), .we(q_ok & m_tile), .waddr({~half, m_col}), .din({m_att, q[31:0]}), .addr({half, hx[8:3]}), .dout(b));
wire [2:0] bx = ~hx[2:0];
wire [3:0] tile_px = ~{b[{2'd1, bx}], b[{2'd0, bx}], b[{2'd3, bx}], b[{2'd2, bx}]};

wire [15:0] dw = d_q[{d_n[3:2], 4'd0} +: 16];
wire  [1:0] db = ~d_n[1:0];
wire  [3:0] obj_px = ~{dw[{2'b10, db}], dw[{2'b11, db}], dw[{2'b00, db}], dw[{2'b01, db}]};
wire  [9:0] dx = {1'b0, d_x} + d_n - 10'd64;
wire        draw = d_on && (obj_px != 4'hF) && (dx < 10'd384);

reg  [7:0] lb0[0:511];
reg  [7:0] lb1[0:511];
reg  [7:0] lb0_q, lb1_q;
wire       clear = ce_pix && (h < 10'd384);
wire [8:0] a_0 = half ? dx[8:0] : hx;
wire [8:0] a_1 = half ? hx : dx[8:0];
wire [7:0] d_0 = half ? {d_c, obj_px} : 8'h0F;
wire [7:0] d_1 = half ? 8'h0F : {d_c, obj_px};
always @(posedge clk) begin
	if (half ? draw : clear) lb0[a_0] <= d_0;
	lb0_q <= lb0[a_0];
end
always @(posedge clk) begin
	if (half ? clear : draw) lb1[a_1] <= d_1;
	lb1_q <= lb1[a_1];
end
wire [7:0] obj_c = half ? lb1_q : lb0_q;

////////////////////   COLOURS   ////////////////////

reg [10:0] pen;
always @(posedge clk) pen <= (obj_c[3:0] != 4'hF) ? {3'd0, obj_c} : {b[38:32], tile_px};

wire [7:0] pal_q0, pal_q1, c_lo, c_hi;
dpram #(11) pal_lo (.clk(clk), .a_addr({pal_bank, a[10:1]}), .a_din(din), .a_we(pal_we & ~a[0]), .a_dout(pal_q0), .b_addr(pen), .b_dout(c_lo));
dpram #(11) pal_hi (.clk(clk), .a_addr({pal_bank, a[10:1]}), .a_din(din), .a_we(pal_we &  a[0]), .a_dout(pal_q1), .b_addr(pen), .b_dout(c_hi));
assign pal_q = a0 ? pal_q1 : pal_q0;

always @(posedge clk) if (ce_pix) rgb <= {c_hi[3:0], c_lo};

endmodule
