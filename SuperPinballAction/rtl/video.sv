//============================================================================
//  Super Pinball Action picture: two layers of 16 x 8 tiles, 256 sprites of
//  8 x 8 to 64 x 64 and a mixer that adds two colours for see-through things
//
//  Each line is drawn into line buffers while the one before it is shown. One
//  SDRAM read brings 16 dots. A line has 360 reads: 66 for the tiles, about 6
//  for refresh, the rest for sprites.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,         // 45.312 MHz, 4 per dot
	input             reset,

	// program side
	input      [14:1] cpu_a,
	input      [15:0] cpu_d,
	input       [1:0] we_spr, we_fg, we_bg, we_pal,
	output     [15:0] q_spr, q_fg, q_bg, q_pal,

	input       [3:0] shake,       // dots / 2 the picture moves to the left, signed
	input             flip,        // added, the board can not do this
	input       [3:0] h_adj, v_adj,

	// picture ROMs in the SDRAM
	output            rom_req,
	output     [20:0] rom_addr,
	input             rom_gnt,     // taken, one clock
	input             rom_step,    // end of an SDRAM slot, one clock
	input      [63:0] rom_q,       // data of the slot before the last rom_step
	input             rom_ok,

	output            vbl_tick,    // one clock at the start of the blanking
	output reg        ce_pix,
	output reg [11:0] rgb,         // R G B
	output reg        hblank, vblank, hsync, vsync,
	output reg        odd,         // for the comparison: MAME shows noise for this combination
	output reg        late         // one clock: a line was not finished
);

////////////////////   TIMING   ////////////////////

reg  [1:0] dp = 0;
wire       ce = (dp == 2'd3);
wire [9:0] h;
wire [8:0] v;
wire       line_end, hb, vb, hs, vs;
always @(posedge clk) dp <= dp + 1'd1;
video_timing timing (.clk(clk), .ce_pix(ce), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
assign vbl_tick = line_end && (v == 9'd239);

// the line that is drawn while v is shown
wire [8:0] vn = (v == 9'd261) ? 9'd0 : v + 1'd1;
reg        start = 0;
reg  [7:0] ty;                                   // line of the game's picture
reg        buf_w = 0;
reg signed [4:0] xs;
always @(posedge clk) begin
	start <= 0;
	if (line_end) xs <= {shake, 1'b0};
	if (ce && h == 0 && vn >= 9'd16 && vn < 9'd240) begin
		start <= 1;
		ty    <= flip ? ~vn[7:0] : vn[7:0];
		buf_w <= vn[0];
	end
	if (reset) start <= 0;
end

////////////////////   MEMORIES   ////////////////////

// first half attributes, second half tile numbers
wire [15:0] fga_c, fgn_c, bga_c, bgn_c, fga, fgn, bga, bgn;
wire [12:0] vram_a;
reg         half;
always @(posedge clk) half <= cpu_a[14];
ram16 #(13) ram_fga (.clk(clk), .a_addr(cpu_a[13:1]), .a_din(cpu_d), .a_we(we_fg & {2{~cpu_a[14]}}), .a_dout(fga_c), .b_addr(vram_a), .b_dout(fga));
ram16 #(13) ram_fgn (.clk(clk), .a_addr(cpu_a[13:1]), .a_din(cpu_d), .a_we(we_fg & {2{cpu_a[14]}}),  .a_dout(fgn_c), .b_addr(vram_a), .b_dout(fgn));
ram16 #(13) ram_bga (.clk(clk), .a_addr(cpu_a[13:1]), .a_din(cpu_d), .a_we(we_bg & {2{~cpu_a[14]}}), .a_dout(bga_c), .b_addr(vram_a), .b_dout(bga));
ram16 #(13) ram_bgn (.clk(clk), .a_addr(cpu_a[13:1]), .a_din(cpu_d), .a_we(we_bg & {2{cpu_a[14]}}),  .a_dout(bgn_c), .b_addr(vram_a), .b_dout(bgn));
assign q_fg = half ? fgn_c : fga_c;
assign q_bg = half ? bgn_c : bga_c;

// a sprite is 8 words
reg   [7:0] sidx;
wire [15:0] sq[0:7], sc[0:7];
reg   [2:0] sword;
always @(posedge clk) sword <= cpu_a[3:1];
assign q_spr = sc[sword];
genvar g;
generate for (g = 0; g < 8; g = g + 1) begin : words
	ram16 #(8) ram (.clk(clk), .a_addr(cpu_a[11:4]), .a_din(cpu_d), .a_we(we_spr & {2{cpu_a[3:1] == g}}), .a_dout(sc[g]), .b_addr(sidx), .b_dout(sq[g]));
end endgenerate

reg  [12:0] pal_a;
wire [15:0] pal_q;
ram16 #(13, 5120) ram_pal (.clk(clk), .a_addr(cpu_a[13:1]), .a_din(cpu_d), .a_we(we_pal), .a_dout(q_pal), .b_addr(pal_a), .b_dout(pal_q));

////////////////////   TILES   ////////////////////

reg  [6:0] ti = 7'd66;                           // column x 2 + layer, foreground first
wire       t_busy = (ti != 7'd66);
assign vram_a = {ty[7:3] + 7'd0, ti[6:1] - {5'd0, xs[4]} & 6'h3F};
reg  [1:0] t_wait;                               // the numbers of this column are not read yet
wire       t_req = t_busy && (t_wait == 0);
wire [20:0] t_addr = ti[0] ? {2'b01, bgn[12:0], ty[2:0], 3'd0} : {2'b00, fgn[12:0], ty[2:0], 3'd0};
always @(posedge clk) begin
	if (t_wait != 0) t_wait <= t_wait - 1'd1;
	if (rom_gnt && t_req) begin ti <= ti + 1'd1; t_wait <= 2'd2; end
	if (start) begin ti <= 0; t_wait <= 2'd3; end
	if (reset) ti <= 7'd66;
end

////////////////////   SPRITES   ////////////////////

// search: two clocks each
reg        scan = 0, ph = 0;
wire [1:0] sz   = sq[2][1:0];
wire [8:0] dy   = {1'b0, ty} - sq[3][8:0];
wire [6:0] size = 7'd8 << sz;
wire       hit  = sq[0][2] && (dy < {2'd0, size});
wire [5:0] row  = sq[0][1] ? (size[5:0] - 1'd1 - dy[5:0]) : dy[5:0];
wire [5:0] keep = (sz == 0) ? 6'h3F : (sz == 1) ? 6'h3C : (sz == 2) ? 6'h30 : 6'h00;
wire [13:0] tile = {sq[1][13:6], (sq[1][5:0] & keep) | {row[5], 1'b0, row[4], 1'b0, row[3], 1'b0}};
wire signed [10:0] sx = {sq[4][9], sq[4][9:0]} - 11'(xs);

// x, first tile, line of the tile, turned, size, colour, priority, see-through
typedef struct packed { logic signed [10:0] x; logic [13:0] t; logic [2:0] r; logic fx; logic [1:0] sz; logic [3:0] col; logic [1:0] pri; logic bln; } spr_t;
spr_t      fifo[0:15];
reg  [3:0] fw = 0, fr = 0;
wire       full  = (fw + 4'd1 == fr);
wire       empty = (fw == fr);
always @(posedge clk) begin
	if (scan) begin
		ph <= ~ph;
		if (ph) begin
			if (hit & full) ph <= 1;
			else begin
				if (hit) begin
					fifo[fw] <= {sx, tile, row[2:0], sq[0][0], sz, sq[2][7:4], sq[0][5:4], sq[0][6]};
					fw <= fw + 1'd1;
				end
				sidx <= sidx + 1'd1;
				if (sidx == 8'hFF) scan <= 0;
			end
		end
	end
	if (start) begin scan <= 1; ph <= 0; sidx <= 0; fw <= 0; end
	if (reset) scan <= 0;
end

// 16 dots of a sprite at a time
spr_t       s;
always @* s = fifo[fr];
reg   [1:0] part;
wire  [1:0] last = (s.sz == 2'd3) ? 2'd3 : (s.sz == 2'd2) ? 2'd1 : 2'd0;
wire  [1:0] src  = s.fx ? last - part : part;
wire signed [10:0] px = s.x + {5'd0, part, 4'd0};
wire        seen = (px > -11'sd16) && (px < 11'sd512);

typedef struct packed { logic is_s; logic lay; logic buf_n; logic [5:0] col; logic [4:0] att; logic signed [10:0] x; logic fx; logic one; logic rt; logic [3:0] pal; logic [1:0] pri; logic bln; } tag_t;
reg         r_req = 0;
reg  [20:0] r_addr;
tag_t       r_tag;
wire        s_gnt = rom_gnt & ~t_req;
always @(posedge clk) begin
	if (s_gnt) r_req <= 0;
	if (~r_req & ~empty) begin
		r_req  <= seen;
		r_addr <= {2'b10, s.t[13:5], s.t[4] | src[1], s.t[3], s.t[2] | src[0], s.t[1], s.r, 3'd0};
		r_tag  <= {1'b1, 1'b0, buf_w, 6'd0, 5'd0, px, s.fx, (s.sz == 2'd0), s.t[0], s.col, s.pri, s.bln};
		part   <= part + 1'd1;
		if (part == last) begin part <= 0; fr <= fr + 1'd1; end
	end
	if (start) begin r_req <= 0; fr <= 0; part <= 0; end
	if (reset) r_req <= 0;
	late <= start & (t_busy | scan | ~empty | r_req);
end

assign rom_req  = ~start & (t_req | r_req);
assign rom_addr = t_req ? t_addr : r_addr;

////////////////////   DATA FROM THE ROMS   ////////////////////

// a read asked for at one rom_step comes after the next one
tag_t      tag1, tag2;
always @(posedge clk) if (rom_step) begin
	tag1 <= t_req ? {1'b0, ti[0], buf_w, ti[6:1], ti[0] ? {1'b0, bga[7:4]} : {fga[3], fga[7:4]}, 21'd0} : r_tag;
	tag2 <= tag1;
end

// tiles: 16 dots with their colour in one word
wire        t_we = rom_ok & ~tag2.is_s;
wire  [6:0] show_w;
wire [68:0] fg_w, bg_w;
ram1 #(7, 69) buf_fg (.clk(clk), .we(t_we & ~tag2.lay), .waddr({tag2.buf_n, tag2.col}), .din({tag2.att, rom_q}), .addr(show_w), .dout(fg_w));
ram1 #(7, 69) buf_bg (.clk(clk), .we(t_we & tag2.lay),  .waddr({tag2.buf_n, tag2.col}), .din({tag2.att, rom_q}), .addr(show_w), .dout(bg_w));

// sprites: 4 dots per clock into 4 memories
reg   [2:0] step = 3'd5;
reg  [63:0] sd;
tag_t       st;
always @(posedge clk) begin
	if (step != 3'd5) step <= step + 1'd1;
	if (rom_ok & tag2.is_s) begin sd <= rom_q; st <= tag2; step <= 0; end
end
wire  [8:0] col4 = st.x[10:2] + {6'd0, step};    // group of 4 dots, 0-127 is the picture
wire  [8:0] dx;
wire        clr;
wire [10:0] sp_q[0:3];
generate for (g = 0; g < 4; g = g + 1) begin : line
	wire signed [5:0] n = {1'b0, step, 2'd0} + 6'(g) - {4'd0, st.x[1:0]};
	wire        in  = (n >= 0) && (st.one ? (n < 6'sd8) : (n < 6'sd16)) && (step != 3'd5) && (col4 < 9'd128);
	wire  [3:0] m   = st.one ? {st.rt, n[2:0] ^ {3{st.fx}}} : n[3:0] ^ {4{st.fx}};
	wire  [3:0] pen = sd[{m ^ 4'd1, 2'b00} +: 4];
	ram2 #(8, 11) buf_sp (.clk(clk), .a_addr({st.buf_n, col4[6:0]}), .a_din({st.bln, st.pri, st.pal, pen}), .a_we(in && pen != 0),
		.b_addr({v[0], dx[8:2]}), .b_din(11'd0), .b_we(clr), .b_dout(sp_q[g]));
end endgenerate

////////////////////   SHOWING   ////////////////////

assign dx = flip ? ~h[8:0] : h[8:0];
wire [9:0] tx = {1'b0, dx} + {6'd0, xs[3:0]};
assign show_w = {v[0], tx[9:4]};
assign clr = ce & ~hb & ~vb & (dx[1:0] == {2{~flip}});   // group of 4 read for the last time

// dp 0: addresses, 1: data are there
reg [10:0] sp;
reg  [8:0] fg;
reg  [7:0] bg;
always @(posedge clk) if (dp == 2'd1) begin
	sp <= sp_q[dx[1:0]];
	fg <= {fg_w[68:64], fg_w[{tx[3:0] ^ 4'd1, 2'b00} +: 4]};
	bg <= {bg_w[67:64], bg_w[{tx[3:0] ^ 4'd1, 2'b00} +: 4]};
end

// What is seen. Banks of 256 colours: 0 sprite, 2 foreground, 3 background when
// something is added to them, + 8 when alone, 10 sprite and 11 foreground added.
localparam [4:0] SP_C = 5'h00, FG_C = 5'h02, BG_C = 5'h03, SP_S = 5'h08, FG_S = 5'h0A, BG_S = 5'h0B, SP_A = 5'h10, FG_A = 5'h11;
wire        spo = (sp[3:0] != 0), fgo = (fg[3:0] != 0), bgo = (bg[3:0] != 0), fgb = fg[8], spb = sp[10];
wire  [1:0] pri = sp[9:8];                       // 0 behind all, 1 behind the foreground, 2 and 3 in front
wire  [7:0] back = bgo ? bg : 8'd0;
reg  [12:0] c1, c2;
reg         add, od;
reg  [12:0] n1, n2;
reg         na, no;
always @* begin
	n2 = {BG_C, back}; na = 0; no = 0;
	if (spo && pri[1]) begin
		if (spb) begin
			na = 1; n1 = {SP_A, sp[7:0]};
			if (fgo) begin n2 = {FG_C, fg[7:0]}; no = fgb; end
		end
		else n1 = {SP_S, sp[7:0]};
	end
	else if (fgo && !fgb) n1 = {FG_S, fg[7:0]};
	else if (fgo) begin
		na = 1; n1 = {FG_A, fg[7:0]};
		if (spo && pri[0]) begin
			if (spb) begin n1 = {SP_A, sp[7:0]}; n2 = {BG_C, bg}; end
			else n2 = {SP_C, sp[7:0]};
		end
		else if (spo) begin                      // a sprite behind all shows where the background is empty
			no = 1;
			if (!bgo && !spb) n2 = {SP_C, sp[7:0]};
		end
	end
	else if (spo && pri[0]) begin
		if (spb) begin na = 1; n1 = {SP_A, sp[7:0]}; end
		else n1 = {SP_S, sp[7:0]};
	end
	else if (bgo) n1 = {BG_S, bg};
	else if (spo) begin
		if (spb) begin na = 1; no = 1; n1 = {SP_A, sp[7:0]}; end
		else n1 = {SP_S, sp[7:0]};
	end
	else n1 = {BG_S, 8'd0};
end

function [3:0] sum(input [3:0] a, input [3:0] b);
	reg [4:0] t;
	begin t = a + b; sum = t[4] ? 4'hF : t[3:0]; end
endfunction

reg [11:0] first, mix;
reg        hb1, vb1, hs1, vs1;
always @(posedge clk) begin
	ce_pix <= ce;
	case (dp)
		2: begin c1 <= n1; c2 <= n2; add <= na; od <= no; end
		3: begin
			pal_a <= c1;
			{hb1, vb1, hs1, vs1} <= {hb, vb, hs, vs};
			// the dot before
			{hblank, vblank, hsync, vsync} <= {hb1, vb1, hs1, vs1};
			rgb <= (hb1 | vb1) ? 12'd0 : {mix[3:0], mix[7:4], mix[11:8]};
			odd <= od_m;
		end
		0: begin pal_a <= c2; add_m <= add; od_m <= od; end
		1: first <= pal_q[11:0];
		default: ;
	endcase
	if (dp == 2) mix <= add_m ? {sum(first[11:8], pal_q[11:8]), sum(first[7:4], pal_q[7:4]), sum(first[3:0], pal_q[3:0])} : first;
end
reg add_m, od_m;

endmodule
