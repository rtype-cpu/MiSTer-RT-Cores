//============================================================================
//  City Bomber picture: two layers of 64 x 32 tiles with line and column
//  scroll, and up to 240 zoomed sprites of 8 x 8 to 64 x 64. Tiles and sprites
//  take their dots from the same 64 KB of character memory.
//
//  This is the lower board GX400 PWB(A)200204B, as in the Nemesis schematics:
//  - On lines 224-239 the sprite memory is copied to a table. The first byte of
//    a sprite is its place there: 0 is drawn first, 240-255 are never drawn.
//  - The sprites of the table are drawn into one of two frame buffers while the
//    other one is shown and wiped. The buffers change places at the start of
//    the vertical blanking.
//  So a sprite is seen two pictures after the tiles written at the same time.
//  The program knows this and writes its scroll values two pictures late.
//
//  Zoom, rounding and the order of the layers follow MAME.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,         // 55.296 MHz, 9 per dot
	input             reset,
	input             pause,       // taken over at vbl_tick
	output reg        held = 0,    // the game stands still, for whole pictures

	// program side
	input      [15:1] cpu_a,
	input      [15:0] cpu_d,
	input       [1:0] we_chr, we_vrm, we_scr, we_spr, we_pal,
	output     [15:0] q_chr, q_vrm,
	output      [7:0] q_scr, q_spr, q_pal,

	input             flip,        // turned by 180 degrees
	input       [3:0] h_adj, v_adj,

	output            vbl_tick,    // one clock at the start of the blanking
	output            ce_dot,
	output            h0, h1,      // the two lowest bits of the dot counter, for the waits of the program
	output reg        ce_pix,
	output reg [14:0] rgb,         // R G B
	output reg        hblank, vblank, hsync, vsync,
	output reg        late_t, late_s // one clock: tiles of a line or sprites of a picture were not finished
);

////////////////////   TIMING   ////////////////////

reg  [3:0] dp = 0;
wire       ce = (dp == 4'd8);
wire [8:0] h, v;
wire       line_end, hb, vb, hs, vs;
always @(posedge clk) dp <= ce ? 4'd0 : dp + 1'd1;
video_timing timing (.clk(clk), .ce_pix(ce), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
assign vbl_tick = line_end && (v == 9'd239);
assign ce_dot = ce;
assign {h1, h0} = h[1:0];

////////////////////   MEMORIES   ////////////////////

reg  [14:0] chr_a;
wire [15:0] chr_q;
ram16 #(15) ram_chr (.clk(clk), .a_addr(cpu_a[15:1]), .a_din(cpu_d), .a_we(we_chr), .a_dout(q_chr), .b_addr(chr_a), .b_dout(chr_q));

// 0000 and 1000 tile numbers, 2000 and 3000 colours (8 bits)
wire [11:0] vrm_a;
wire [15:0] name_q, name_c;
wire  [7:0] col_q, col_c;
reg         csel;
always @(posedge clk) csel <= cpu_a[13];
ram16 #(12) ram_name (.clk(clk), .a_addr(cpu_a[12:1]), .a_din(cpu_d), .a_we(we_vrm & {2{~cpu_a[13]}}), .a_dout(name_c), .b_addr(vrm_a), .b_dout(name_q));
ram8  #(12) ram_col  (.clk(clk), .a_addr(cpu_a[12:1]), .a_din(cpu_d[7:0]), .a_we(we_vrm[0] & cpu_a[13]), .a_dout(col_c), .b_addr(vrm_a), .b_dout(col_q));
assign q_vrm = csel ? {8'd0, col_c} : name_c;

reg  [10:0] scr_a;
wire  [7:0] scr_q;
ram8 #(11) ram_scr (.clk(clk), .a_addr(cpu_a[11:1]), .a_din(cpu_d[7:0]), .a_we(we_scr[0]), .a_dout(q_scr), .b_addr(scr_a), .b_dout(scr_q));

// a sprite is 8 bytes: place, size, zoom, tile, colour, x, y, nothing
genvar g;
wire  [7:0] sidx;
wire  [7:0] sc[0:7], sq[0:7];
reg   [2:0] sword;
always @(posedge clk) sword <= cpu_a[3:1];
assign q_spr = sc[sword];
generate for (g = 0; g < 8; g = g + 1) begin : words
	ram8 #(8) ram (.clk(clk), .a_addr(cpu_a[11:4]), .a_din(cpu_d[7:0]), .a_we(we_spr[0] & (cpu_a[3:1] == g)), .a_dout(sc[g]), .b_addr(sidx), .b_dout(sq[g]));
end endgenerate

wire [10:0] pal_a;
wire  [7:0] pal_h, pal_l, pc_h, pc_l;
reg         psel;
always @(posedge clk) psel <= cpu_a[1];
ram8 #(11) ram_palh (.clk(clk), .a_addr(cpu_a[12:2]), .a_din(cpu_d[7:0]), .a_we(we_pal[0] & ~cpu_a[1]), .a_dout(pc_h), .b_addr(pal_a), .b_dout(pal_h));
ram8 #(11) ram_pall (.clk(clk), .a_addr(cpu_a[12:2]), .a_din(cpu_d[7:0]), .a_we(we_pal[0] & cpu_a[1]),  .a_dout(pc_l), .b_addr(pal_a), .b_dout(pal_l));
assign q_pal = psel ? pc_l : pc_h;

////////////////////   TILES   ////////////////////

// In the blanking before each line its 33 tiles of both layers are put into two
// line buffers, 8 clocks each.
wire  [8:0] vn = v + 1'd1;                       // the line that comes
wire        want = (vn >= 9'd16) && (vn < 9'd240);
reg         run = 0, lay = 0, first = 0;
reg   [2:0] ts = 0;                              // step
reg   [5:0] tk = 0;                              // tile of the line
reg   [7:0] yy;
reg   [8:0] s9;
wire  [8:0] x0   = flip ? 9'd504 + s9 : s9;      // layer dot of the first dot of the line
wire  [5:0] tcol = flip ? x0[8:3] - tk : x0[8:3] + tk;
reg   [7:0] ty;
reg   [6:0] at;
reg   [2:0] row;
reg  [10:0] num;
reg         fx, solid, some, mask, front;
assign vrm_a = {lay, ty[7:3], tcol};
wire        t_chr = run & ~first & (ts == 3'd5 || ts == 3'd6);
wire [14:0] t_adr = {num, row, ts == 3'd6};

// writing the tile before
reg         pw = 0;
reg   [2:0] pn;
reg  [31:0] pd;
reg         p_lay, p_fx, p_solid, p_some, p_mask, p_front;
reg   [6:0] p_at;
reg signed [9:0] px;                             // dot of the line
reg         p_load = 0, o_lay;
reg   [5:0] o_tk;
reg  [15:0] c1;
wire  [2:0] pu = pn ^ {3{p_fx}};
wire  [3:0] pp = pd[{~pu, 2'b00} +: 4];
wire signed [9:0] pxn = px + {7'd0, pn};
wire        p_we = pw & ~pxn[9] & ~pxn[8];
wire        p_on = p_some & (p_solid | pp != 0);
wire [13:0] p_din = {p_on & p_mask, p_on, p_front, p_at, pp};

always @(posedge clk) begin
	late_t <= 0;
	if (ce && h == 9'd256 && want) begin
		run <= 1; first <= 1; lay <= 0; ts <= 0; tk <= 0;
		yy <= flip ? ~vn[7:0] : vn[7:0];
	end
	else if (run) begin
		ts <= ts + 1'd1;
		if (first) case (ts)                      // the line scroll of the layer
			0: scr_a <= {1'b0, lay, 1'b0, yy};
			1: scr_a <= {1'b0, lay, 1'b1, yy};
			2: s9[7:0] <= scr_q;
			3: begin s9[8] <= scr_q[0]; first <= 0; ts <= 0; end
			default: ;
		endcase
		else case (ts)
			0: scr_a <= {4'b1111, ~lay, tcol ^ {flip, 5'd0}};
			2: ty <= yy + scr_q;
			4: begin
				num <= name_q[10:0]; row <= ty[2:0] ^ {3{name_q[11]}};
				solid <= ~name_q[13] | (name_q[15:14] == 2'b01); some <= (name_q[15:11] != 0);
				mask <= name_q[12]; front <= name_q[14] | name_q[12];
				at <= col_q[6:0]; fx <= col_q[7];
			end
			7: begin
				tk <= tk + 1'd1;
				if (tk == 6'd32) begin
					tk <= 0; lay <= 1; first <= 1;
					if (lay) run <= 0;
				end
			end
			default: ;
		endcase
	end

	// data from the character memory: first half at step 7, second one later
	p_load <= run & ~first & (ts == 3'd7);
	if (ts == 3'd7) begin c1 <= chr_q; o_tk <= tk; o_lay <= lay; end
	if (pw) begin pn <= pn + 1'd1; if (pn == 3'd7) pw <= 0; end
	if (p_load) begin
		pd <= {c1, chr_q}; pw <= 1; pn <= 0;
		{p_lay, p_solid, p_some, p_mask, p_front, p_at} <= {o_lay, solid, some, mask, front, at};
		p_fx <= fx ^ flip;
		px <= {1'b0, o_tk, 3'd0} - {7'd0, flip ? ~x0[2:0] : x0[2:0]};
	end

	if (line_end & run) late_t <= 1;
	if (reset) begin run <= 0; pw <= 0; end
end

// {hides sprites, seen, front, colour 7, dot 4}
wire [13:0] l0_q, l1_q;
wire  [7:0] show_x = h[7:0];
ram1 #(8, 14) buf0 (.clk(clk), .we(p_we & ~p_lay), .waddr(pxn[7:0]), .din(p_din), .addr(show_x), .dout(l0_q));
ram1 #(8, 14) buf1 (.clk(clk), .we(p_we & p_lay),  .waddr(pxn[7:0]), .din(p_din), .addr(show_x), .dout(l1_q));

////////////////////   SPRITE TABLE   ////////////////////

assign sidx = {v[3:0], h[7:4]};
wire        copy = ce && ~held && (v[8:4] == 5'd14) && ~h[8] && (h[3:0] == 4'd15);
wire [47:0] tab_q;
reg   [7:0] n = 8'd240;                          // sprite being drawn
ram1 #(8, 48) table_ram (.clk(clk), .we(copy), .waddr(sq[0]), .din({sq[1], sq[2], sq[3], sq[4], sq[5], sq[6]}), .addr(n), .dout(tab_q));

////////////////////   SPRITES   ////////////////////

wire  [7:0] b_size = tab_q[47:40], b_zoom = tab_q[39:32], b_code = tab_q[31:24], b_attr = tab_q[23:16], b_x = tab_q[15:8], b_y = tab_q[7:0];
wire  [9:0] zoom = {b_size[7:6], b_zoom};
wire  [9:0] code = {b_attr[7:6], b_code};
// 0-3 = 8, 16, 32, 64 dots
reg   [1:0] lw, lh;
always @* case (b_size[5:3])
	3'd0: {lw, lh} = {2'd2, 2'd2};
	3'd1: {lw, lh} = {2'd1, 2'd2};
	3'd2: {lw, lh} = {2'd2, 2'd1};
	3'd3: {lw, lh} = {2'd3, 2'd3};
	3'd4: {lw, lh} = {2'd0, 2'd0};
	3'd5: {lw, lh} = {2'd1, 2'd0};
	3'd6: {lw, lh} = {2'd0, 2'd1};
	3'd7: {lw, lh} = {2'd1, 2'd1};
endcase

// Dividing: 24 bits, one a clock
reg  [23:0] dv_n;
reg  [14:0] dv_d;
reg  [15:0] dv_r;
reg   [4:0] dv_c = 0;
wire [15:0] dv_t = {dv_r[14:0], dv_n[23]};
wire        dv_g = (dv_t >= {1'b0, dv_d});

localparam [3:0] IDLE = 0, READ = 1, LOOK = 2, SIZE = 3, STEPX = 4, STEPY = 5, PLACE = 6, CLIP = 7, MULX = 8, MULY = 9, WAITM = 10, LINE = 11, DRAW = 12, NEXT = 13;
reg   [3:0] st = IDLE;
reg         buf_d = 0;                           // buffer that is drawn
reg   [1:0] wt;
reg  [23:0] z;
reg         f_x, f_y, big;
reg signed [15:0] sx, sy;
reg  [14:0] dw, dh;                              // size on the screen
reg  [22:0] dx, dy;                              // step in the sprite, 16 bits of fraction
wire [30:0] zw = {7'd0, z} << (3'd3 + lw), zh = {7'd0, z} << (3'd3 + lh);
wire [30:0] zwr = zw + 31'h8000, zhr = zh + 31'h8000;
wire signed [15:0] ex = sx + $signed({1'b0, dw}) - 16'sd1, ey = sy + $signed({1'b0, dh}) - 16'sd1;
reg  [14:0] ux, uy;                              // first dot and line, counted in the sprite
reg   [7:0] fx0, xl, yl, x, y;
reg  [14:0] m_a;
reg  [22:0] m_b;
reg  [22:0] m_p;
always @(posedge clk) m_p <= 23'(m_a * m_b);
reg  [22:0] ax0, ax, ay;
wire [22:0] ax_n = f_x ? ax - dx : ax + dx, ay_n = f_y ? ay - dy : ay + dy;
wire  [5:0] u = ax[21:16], w = ay[21:16];
// dots before this one in the character memory
wire [11:0] off = ({6'd0, w} << (3'd3 + lw)) | {6'd0, u};
wire [16:0] base = {code, 7'd0};
wire [16:0] keep = 17'h1FFFF << (4'd6 + lw + lh);
wire [16:0] dot  = (base & keep) | {5'd0, off};
wire        go   = (st == DRAW) & ~t_chr;

reg   [1:0] v1 = 0;                              // stages: address, data
reg   [1:0] d1, d2;
reg   [7:0] x1, x2, y1, y2;
reg   [3:0] pal;
reg         g1 = 0, g2 = 0, b1, b2;
reg   [3:0] pal1, pal2;
wire  [3:0] sp = chr_q[{~d2, 2'b00} +: 4];

always @(posedge clk) begin
	late_s <= 0;
	if (dv_c != 0) begin
		dv_c <= dv_c - 1'd1;
		dv_r <= dv_g ? dv_t - {1'b0, dv_d} : dv_t;
		dv_n <= {dv_n[22:0], dv_g};
	end
	chr_a <= t_chr ? t_adr : dot[16:2];
	g1 <= go; d1 <= dot[1:0]; x1 <= x; y1 <= y; pal1 <= pal; b1 <= buf_d;
	g2 <= g1; d2 <= d1; x2 <= x1; y2 <= y1; pal2 <= pal1; b2 <= b1;

	case (st)
		IDLE: ;
		READ: begin wt <= wt + 1'd1; if (wt == 2'd1) st <= LOOK; end
		LOOK: begin
			wt <= 0;
			pal <= b_attr[4:1];
			f_x <= b_size[0] ^ flip; f_y <= b_attr[5] ^ flip;
			dv_n <= 24'h800000; dv_d <= {5'd0, zoom}; dv_r <= 0; dv_c <= 5'd24;
			st <= (zoom == 0 || (b_zoom == 8'hFF && code == 0)) ? NEXT : SIZE;
		end
		SIZE: if (dv_c == 0) begin
			wt <= wt + 1'd1;
			if (wt == 0) z <= dv_n + 24'h2AB;
			if (wt == 1) begin
				dw <= zwr[30:16]; dh <= zhr[30:16];
				sx <= flip ? 16'sd256 - $signed({1'b0, zw[30:16]}) - $signed({{8{b_attr[0]}}, b_x}) : $signed({{8{b_attr[0]}}, b_x});
				sy <= flip ? 16'sd256 - $signed({1'b0, zh[30:16]}) - $signed({8'd0, b_y}) : $signed({8'd0, b_y});
			end
			if (wt == 2) begin
				wt <= 0;
				dv_n <= 24'h080000 << lw; dv_d <= dw; dv_r <= 0; dv_c <= 5'd24;
				st <= (dw == 0 || dh == 0 || ex < 0 || sx > 255 || ey < 16 || sy > 239) ? NEXT : STEPX;
			end
		end
		STEPX: if (dv_c == 0) begin
			dx <= dv_n[22:0];
			dv_n <= 24'h080000 << lh; dv_d <= dh; dv_r <= 0; dv_c <= 5'd24;
			st <= STEPY;
		end
		STEPY: if (dv_c == 0) begin dy <= dv_n[22:0]; st <= PLACE; end
		PLACE: begin
			fx0 <= (sx < 0) ? 8'd0 : sx[7:0];
			y   <= (sy < 16) ? 8'd16 : sy[7:0];
			xl  <= (ex > 255) ? 8'd255 : ex[7:0];
			yl  <= (ey > 239) ? 8'd239 : ey[7:0];
			ux  <= (sx < 0) ? 15'(-sx) : 15'd0;
			uy  <= (sy < 16) ? 15'(16'sd16 - sy) : 15'd0;
			st  <= CLIP;
		end
		CLIP: begin
			m_a <= f_x ? dw - 15'd1 - ux : ux; m_b <= dx;
			st <= MULX;
		end
		MULX: begin m_a <= f_y ? dh - 15'd1 - uy : uy; m_b <= dy; st <= MULY; end
		MULY: begin ax0 <= m_p; st <= WAITM; end
		WAITM: begin ay <= m_p; st <= LINE; end
		LINE: begin ax <= ax0; x <= fx0; st <= DRAW; end
		DRAW: if (go) begin
			ax <= ax_n; x <= x + 1'd1;
			if (x == xl) begin
				ay <= ay_n; y <= y + 1'd1; ax <= ax0; x <= fx0;
				if (y == yl) st <= NEXT;
			end
		end
		NEXT: begin
			n <= n + 1'd1; wt <= 0;
			st <= (n == 8'd239) ? IDLE : READ;
		end
		default: st <= IDLE;
	endcase

	if (vbl_tick) begin
		late_s <= (st != IDLE);
		held <= pause;
		if (~held) buf_d <= ~buf_d;              // a pause keeps showing the buffer that was next
		if (~pause) begin n <= 0; wt <= 0; st <= READ; dv_c <= 0; end
	end
	if (reset) begin st <= IDLE; held <= 0; end
end

// Two frame buffers of 256 x 224: colour and dot, 0 = nothing
wire        s_we = g2 & (sp != 0);
wire [15:0] s_ad = {8'(y2 - 8'd16), x2};
wire [15:0] r_ad = {8'(v[7:0] - 8'd16), h[7:0]};
wire        wipe = ce & ~hb & ~vb & ~held;
wire  [7:0] fb_q[0:1];
generate for (g = 0; g < 2; g = g + 1) begin : frame
	wire mine = (buf_d == g);                     // drawn now
	wire wd   = s_we & (b2 == g);
	ram1 #(16, 8, 57344) ram (.clk(clk), .we(wd | (~mine & wipe)), .waddr(wd ? s_ad : r_ad), .din(wd ? {pal2, sp} : 8'd0), .addr(r_ad), .dout(fb_q[g]));
end endgenerate

////////////////////   SHOWING   ////////////////////

// dp 0: h is new, 1: memories are read, 2: chosen, 3: colour memory, 4: colour
reg  [10:0] c;
assign pal_a = c;
wire  [7:0] sd = fb_q[~buf_d];
wire        o0 = l0_q[12], o1 = l1_q[12], f0 = l0_q[11], f1 = l1_q[11];
wire        hide = l0_q[13] | l1_q[13];
wire        top1 = o1 & (~o0 | (f1 & ~f0));      // layer 1 only wins with a front tile over a back tile
reg         hb1, vb1, hs1, vs1;
always @(posedge clk) begin
	ce_pix <= 0;
	case (dp)
		2: c <= (sd[3:0] != 0 & ~hide) ? {3'd0, sd} : top1 ? l1_q[10:0] : o0 ? l0_q[10:0] : 11'd0;
		4: begin
			ce_pix <= 1;
			{hblank, vblank, hsync, vsync} <= {hb, vb, hs, vs};
			rgb <= (hb | vb) ? 15'd0 : {pal_l[4:0], pal_h[1:0], pal_l[7:5], pal_h[6:2]};
		end
		default: ;
	endcase
end

endmodule
