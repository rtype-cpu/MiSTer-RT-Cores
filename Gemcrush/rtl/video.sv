//============================================================================
//  Picture part of the TC0091LVC
//
//  Two scrolling tile layers and the sprites have their patterns in the ROM,
//  the text layer has them in the video RAM. Every line is made during the
//  line before. The sprite list and the scroll values are copied at the start
//  of the vertical blanking and used for the picture after it.
//
//  Video RAM as the processor sees it (bank 10 to 1f, 4 KB each):
//    0000-3fff nothing, 4000-7fff and more: patterns of the text layer,
//    8000 tiles of layer 0, 9000 layer 1, a000 text, b000-b3ff sprites
//    (125 of 8 bytes) with the scroll values at b3f4 and b3fc.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             reset,
	input             as_mame,

	input             ce_pix,
	input       [8:0] h,
	input       [8:0] v,
	input             line_end,
	input             vbl_tick,    // end of line 239

	input      [31:0] tile_bank,   // fe00 to fe03, fe00 in the low byte
	input       [7:0] ctrl,        // fe04: bit 5 picture on, 4 upside down, 3 layer 0 behind all sprites

	input      [15:0] a,           // video RAM, processor side
	input       [7:0] din,
	input             we,
	output      [7:0] q,

	output            gfx_rd,      // stays until gfx_ok
	output     [16:0] gfx_addr,    // 32 bits each
	input      [31:0] gfx_q,
	input             gfx_ok,

	output reg  [7:0] color        // one pixel after h
);

wire flip = ctrl[4];

////////////////////   VIDEO RAM   ////////////////////

reg  [15:0] ra;                    // picture side, 32 bits at a time
wire  [7:0] vq[0:3];
wire [31:0] rq = {vq[3], vq[2], vq[1], vq[0]};
reg   [1:0] a_l;
reg         a_none;
wire        a_low = (a[15:14] == 2'b00);
always @(posedge clk) begin a_l <= a[1:0]; a_none <= a_low; end
wire  [7:0] cq[0:3];
assign q = a_none ? 8'h00 : cq[a_l];
reg         ra_none;
always @(posedge clk) ra_none <= (ra[15:14] == 2'b00);
wire [31:0] rd32 = ra_none ? 32'd0 : rq;

genvar i;
generate for (i = 0; i < 4; i = i + 1) begin : vram
	dpram #(14) lane (.clk(clk), .a_addr(a[15:2]), .a_din(din), .a_we(we & ~a_low & (a[1:0] == i)), .a_dout(cq[i]), .b_addr(ra[15:2]), .b_dout(vq[i]));
end endgenerate

////////////////////   SPRITE LIST   ////////////////////

// The program's side is a second copy of b000-b3ff, the other side is what the
// sprites are drawn from.
reg   [8:0] cp = 9'h1FF;           // 0-255 while copying
reg   [7:0] cp_d;
reg         cp_we = 0;
wire [31:0] live_q, spr_q;
reg   [7:0] spr_a;
generate for (i = 0; i < 4; i = i + 1) begin : sram
	rom #(8) live (.clk(clk), .we(we && a[15:10] == 6'b1011_00 && a[1:0] == i), .waddr(a[9:2]), .din(din), .addr(cp[7:0]), .dout(live_q[8*i +: 8]));
	rom #(8) list (.clk(clk), .we(cp_we), .waddr(cp_d), .din(live_q[8*i +: 8]), .addr(spr_a), .dout(spr_q[8*i +: 8]));
end endgenerate

reg [8:0] sx0 = 0, sx1 = 0;
reg [7:0] sy0 = 0, sy1 = 0;
always @(posedge clk) begin
	cp_we <= ~cp[8]; cp_d <= cp[7:0];
	if (~cp[8]) cp <= cp + 1'd1;
	if (vbl_tick) cp <= 0;
	if (cp_we) case (cp_d)
		8'hFD: {sy0, sx0} <= {live_q[23:16], live_q[8:0]};
		8'hFF: {sy1, sx1} <= {live_q[23:16], live_q[8:0]};
		default: ;
	endcase
end

////////////////////   PATTERNS FROM THE ROM   ////////////////////

reg         t_rd = 0, s_rd = 0;    // tiles, sprites
reg  [16:0] t_addr, s_addr;
reg         busy = 0, who = 0;     // who: 1 = sprites
reg         stale = 0;             // started for the line before, not wanted any more
reg         line_go = 0;
always @(posedge clk) line_go <= line_end;
assign gfx_rd   = busy;
assign gfx_addr = who ? s_addr : t_addr;
wire   t_ok = gfx_ok & ~who & ~stale;
wire   s_ok = gfx_ok & who & ~stale;
always @(posedge clk) begin
	if (busy) begin if (gfx_ok) busy <= 0; end
	else if (line_go) ;
	else if (t_rd & ~t_ok) begin busy <= 1; who <= 0; end
	else if (s_rd & ~s_ok) begin busy <= 1; who <= 1; end
	if (gfx_ok) stale <= 0;
	else if (line_go & busy) stale <= 1;
end

// four bits a pixel, x = 0 is the left pixel
function [3:0] pix(input [31:0] d, input [2:0] x);
	reg [15:0] w;
	begin
		w = x[2] ? d[31:16] : d[15:0];
		pix = {w[{2'b11, x[1:0]}], w[{2'b10, x[1:0]}], w[{2'b01, x[1:0]}], w[{2'b00, x[1:0]}]};
	end
endfunction

////////////////////   TILE LAYERS   ////////////////////

reg  [8:0] line;                   // the line being made
reg        bank = 0;               // line buffer being written
always @(posedge clk) if (line_end) begin
	line <= (v >= 9'd255) ? 9'd0 : v + 9'd2;    // only lines 16 to 239 matter
	bank <= ~bank;
end
wire [8:0] ln = line;

// Positions in the 512 x 256 layer. Turned, the counting runs backwards. The
// low bits of the scroll value go through a strange change then.
function [8:0] turned(input [8:0] s);
	reg [1:0] lo;
	begin lo = s[1:0] - 2'd3; turned = {s[8:2], lo} ^ 9'h00F; end
endfunction
wire [8:0] tx0 = turned(sx0), tx1 = turned(sx1);

localparam [2:0] T_IDLE = 0, T_MAP = 1, T_MAP2 = 2, T_MAP3 = 3, T_PAT = 4, T_PAT2 = 5, T_PAT3 = 6, T_DRAW = 7;
reg  [2:0] ts = T_IDLE;
reg  [1:0] lay = 0;                // 0 = layer 1, 1 = layer 0, 2 = text
reg  [8:0] px = 0;                 // pixel being written
reg  [8:0] lx;                     // its place in the layer
reg  [7:0] ly;
reg  [3:0] tcol;
reg [31:0] tpat;
wire [7:0] ln_y = flip ? ~ln[7:0] : ln[7:0];
wire [15:0] map = lx[3] ? rd32[31:16] : rd32[15:0];
wire [7:0] tbank = tile_bank[{map[11:10], 3'b000} +: 8];
wire       lb_we = (ts == T_DRAW);
wire [7:0] lb_d  = {tcol, pix(tpat, lx[2:0])};

always @(posedge clk) begin
	case (ts)
		T_IDLE: ;
		T_MAP: begin
			ra <= {4'b10_00 | ((lay == 2'd2) ? 4'd2 : (lay == 2'd0) ? 4'd1 : 4'd0), ly[7:3], lx[8:4], 2'b00};
			ts <= T_MAP2;
		end
		T_MAP2: ts <= T_MAP3;
		T_MAP3: begin
			tcol <= map[15:12];
			if (lay == 2'd2) ra <= {map[10:0], ly[2:0], 2'b00};
			t_addr <= {tbank[3:0], map[9:0], ly[2:0]};
			ts <= T_PAT;
			if (lay != 2'd2) t_rd <= 1;
		end
		T_PAT:  if (lay == 2'd2) ts <= T_PAT2;
			else if (t_ok) begin t_rd <= 0; tpat <= gfx_q; ts <= T_DRAW; end
		T_PAT2: begin tpat <= rd32; ts <= T_DRAW; end
		T_DRAW: begin
			px <= px + 1'd1;
			lx <= flip ? lx - 1'd1 : lx + 1'd1;
			if (lx[2:0] == (flip ? 3'd0 : 3'd7)) ts <= T_MAP;
			if (px == 9'd319) begin
				px <= 0;
				lay <= lay + 1'd1;
				ts <= (lay == 2'd2) ? T_IDLE : T_MAP;
				if (lay == 2'd0) begin lx <= flip ? 9'd330 - tx0 : -9'd28 - sx0; ly <= ln_y - sy0; end
				else             begin lx <= flip ? 9'd327       : 9'd8;         ly <= ln_y; end
			end
		end
		default: ts <= T_IDLE;
	endcase
	if (line_go) begin
		ts <= T_MAP; lay <= 0; px <= 0; t_rd <= 0;
		lx <= flip ? 9'd340 - tx1 : -9'd38 - sx1; ly <= ln_y - sy1;
	end
end

wire [7:0] l1_q, l0_q, tx_q, sp_q;
rom #(10) lb1 (.clk(clk), .we(lb_we && lay == 2'd0), .waddr({bank, px}), .din(lb_d), .addr({~bank, h}), .dout(l1_q));
rom #(10) lb0 (.clk(clk), .we(lb_we && lay == 2'd1), .waddr({bank, px}), .din(lb_d), .addr({~bank, h}), .dout(l0_q));
rom #(10) lbt (.clk(clk), .we(lb_we && lay == 2'd2), .waddr({bank, px}), .din(lb_d), .addr({~bank, h}), .dout(tx_q));

////////////////////   SPRITES   ////////////////////

// The first sprite of the list is in front. One that is behind layer 0 still
// covers the ones after it.
localparam [2:0] S_IDLE = 0, S_POS = 1, S_POS2 = 2, S_ATTR = 3, S_ATTR2 = 4, S_GFX = 5, S_WAIT = 6;
reg  [2:0] ss = S_IDLE;
reg  [6:0] n;
reg  [8:0] ox;                     // left edge
reg  [3:0] row;
reg        half;
reg [15:0] code;
reg  [3:0] scol;
reg        sfx;

wire [8:0] raw_x = spr_q[8:0];
wire [7:0] raw_y = spr_q[23:16];
wire [7:0] in_y  = ln[7:0] - (flip ? 8'd240 - raw_y : raw_y);

reg        s_have = 0;             // a pattern has come from the ROM
reg [31:0] s_pat;
reg        d_full = 0;             // eight pixels waiting to be written
reg [31:0] d_pat;
reg  [8:0] d_x;
reg  [3:0] d_col;
reg        d_fx;
reg        w_on = 0;               // eight pixels being written
reg  [2:0] w_n;
reg [31:0] w_pat;
reg  [8:0] w_x;
reg  [3:0] w_col;
reg        w_fx;
wire       w_last = w_on & (w_n == 3'd7);
wire       d_take = d_full & (~w_on | w_last);

always @(posedge clk) begin
	case (ss)
		S_IDLE: ;
		S_POS:   begin spr_a <= {n, 1'b1}; ss <= S_POS2; end
		S_POS2:  begin spr_a <= {n, 1'b0}; ss <= S_ATTR; end
		S_ATTR:  begin                                                     // the position is here
			ox <= flip ? 9'd304 - raw_x : raw_x; row <= in_y[3:0]; half <= 0;
			if (in_y < 8'd16 && !(as_mame && (raw_y == 8'd239 || raw_x == 9'd319))) ss <= S_ATTR2;
			else begin n <= n + 1'd1; ss <= (n == 7'd124) ? S_IDLE : S_POS; end
		end
		S_ATTR2: begin                                                     // code and colour are here
			code <= spr_q[15:0]; scol <= spr_q[19:16]; sfx <= spr_q[24] ^ flip;
			row <= row ^ {4{spr_q[25] ^ flip}};
			ss <= S_GFX;
		end
		S_GFX: begin
			s_addr <= {code[11:0], row[3], half ^ sfx, row[2:0]};
			s_rd <= 1; ss <= S_WAIT;
		end
		S_WAIT: if (s_ok) s_rd <= 0;
		default: ss <= S_IDLE;
	endcase

	// the pattern moves on as soon as there is room
	if (s_ok) begin s_have <= 1; s_pat <= gfx_q; end
	if (s_have & (~d_full | d_take)) begin
		s_have <= 0; d_full <= 1; d_pat <= s_pat; d_x <= half ? ox + 9'd8 : ox; d_col <= scol; d_fx <= sfx;
		half <= 1;
		if (~half) ss <= S_GFX;
		else begin n <= n + 1'd1; ss <= (n == 7'd124) ? S_IDLE : S_POS; end
	end
	else if (d_take) d_full <= 0;

	w_n <= w_n + 1'd1;
	if (w_last) w_on <= 0;
	if (d_take) begin w_on <= 1; w_n <= 0; w_pat <= d_pat; w_x <= d_x; w_col <= d_col; w_fx <= d_fx; end

	if (line_go) begin ss <= S_POS; n <= 0; s_rd <= 0; s_have <= 0; d_full <= 0; w_on <= 0; end
end
// One bit for each pixel that has a sprite: made for the next line, seen in this one
reg  [511:0] used = 0, seen = 0;
wire   [8:0] w_p   = w_x + w_n;
wire   [3:0] w_pen = pix(w_pat, w_n ^ {3{w_fx}});
wire         w_we  = w_on && (w_pen != 0) && !used[w_p];
always @(posedge clk) begin
	if (w_we) used[w_p] <= 1;
	if (line_end) begin seen <= used; used <= 0; end
end
rom #(10) lbs (.clk(clk), .we(w_we), .waddr({bank, w_p}), .din({w_col, w_pen}), .addr({~bank, h}), .dout(sp_q));

reg seen_q;
always @(posedge clk) seen_q <= seen[h];

////////////////////   ALL TOGETHER   ////////////////////

wire spr_on = seen_q & ~(sp_q[7] & (l0_q[3:0] != 0) & ~ctrl[3]);
always @(posedge clk) if (ce_pix)
	color <= (tx_q[3:0] != 0) ? tx_q : spr_on ? sp_q : (l0_q[3:0] != 0) ? l0_q : l1_q;

endmodule
