//============================================================================
//  Sprites: the CG24173 + CG24143 pair (Kaneko "Super Nova" sprites)
//
//  1024 entries of 16 bytes. A sprite is 16 to 64 pixels wide and high, packed
//  like the pictures (see blit.sv), and can shrink or grow by two factors in
//  each direction. The rules are those of MAME's sknsspr.cpp.
//
//  Unpacked sprites of 16 x 16 pixels are kept: the texts of the test menu are
//  about 1000 sprites, the same letters again and again.
//
//  At the start of the vertical blanking the list and the registers are copied
//  and all sprites are drawn into one picture memory before the first line is
//  shown. Clearing it is only a change of a mark: a pixel with the old mark
//  counts as empty and is wiped when the display reads it. When the program wants
//  no clearing (register 1, bit 2), frames.sv puts the older sprites below.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sprites
(
	input             clk,
	input             reset,
	input             start,         // one clock, start of the vertical blanking
	output            active,
	output reg        late,          // was still drawing at the next start

	// list memory of the 68000, second port
	output reg [12:0] list_a,
	input      [15:0] list_q,
	// registers, low halves: 0 (00), 1 (04), 2 (08) ... 15 (3C)
	input      [15:0] regs[0:15],

	// sprite ROM, 8 words at a time
	output reg        rom_req = 0,
	output     [23:0] rom_addr,
	input             rom_ack,
	input             rom_valid,
	input      [15:0] rom_data,

	// display: colour of a pixel, valid 3 clocks after rd
	input             rd,
	input       [8:0] rd_x,
	input       [7:0] rd_y,
	output reg [15:0] rd_q
);

// ======== copy of the list: 4096 x 32 ========
reg         copy = 0, copy1, copy2;
reg  [12:0] ca1;
reg  [11:0] ea;
wire [31:0] eq;
reg  [15:0] r[0:15];
always @(posedge clk) begin
	copy1 <= copy; copy2 <= copy1; ca1 <= list_a;
	if (copy) begin
		list_a <= list_a + 1'd1;
		if (&list_a) copy <= 0;
	end
	if (start) begin copy <= 1; list_a <= 0; for (int i = 0; i < 16; i++) r[i] <= regs[i]; end
end
// list_q belongs to the address of the clock before
reg [15:0] low;
always @(posedge clk) if (copy1 & ~ca1[0]) low <= list_q;
ram1r1w #(12, 32) list (.clk(clk), .we(copy1 & ca1[0]), .wa(ca1[12:1]), .d({list_q, low}), .ra(ea), .q(eq));

// ======== list reader ========
wire        off      = r[1][3];
wire  [1:0] flip     = r[1][1:0];             // 1 = x, 0 = y
wire signed [15:0] scroll_y = {r[2][14], r[2][14:0]};
wire signed [15:0] scroll_x = {r[4][14], r[4][14:0]};
wire  [1:0] grp;

localparam [3:0] S_IDLE = 0, S_COPY = 1, S_E0 = 2, S_E1 = 3, S_E2 = 4, S_E3 = 5, S_E4 = 6, S_E5 = 7, S_POS = 8, S_POS2 = 9, S_DEC = 10, S_NEXT = 11, S_HIT = 12;
reg   [3:0] st = S_IDLE;
reg  [10:0] num;
reg  [31:0] s0, s1, s2, s3;
reg  [15:0] xpos, ypos;
reg   [5:0] colour;
reg   [1:0] pri;
reg  [26:0] from, endrom;
assign grp = s0[12:11];
wire  [2:0] joint = s0[15:13];

// decoded sprite kept in the buffer: the same one again needs no new decoding
reg         kept = 0;
reg  [26:0] kept_from, kept_end;
reg   [3:0] kept_size;
reg         kept_buf, kept_empty;

// the last 64 sprites of 16 x 16 pixels
wire        is16 = s0[29:28] == 0 && s0[25:24] == 0;
reg  [63:0] have16 = 0, hit = 0, empty16;
reg  [26:0] tag[0:63];
reg   [9:0] len[0:63];
reg   [5:0] next = 0, slot, hit_slot;
always_comb begin hit_slot = 0; for (int i = 0; i < 64; i++) if (hit[i]) hit_slot = hit_slot | 6'(i); end
always @(posedge clk) for (int i = 0; i < 64; i++) hit[i] <= have16[i] && tag[i] == from;
reg         empty;                            // the present sprite has no pixels

// sprite handed to the drawing part
reg         job = 0;                          // waits for the drawing part
reg         j_buf, j_small;
reg   [5:0] j_slot;
reg  [15:0] j_x, j_y;
reg   [1:0] j_w, j_h;
reg         j_fx, j_fy;
reg  [15:0] j_zxm, j_zxs, j_zym, j_zys;
reg   [7:0] j_col;
wire        draw_busy;
wire        draw_buf, draw_small;
wire  [5:0] draw_slot;

reg         dec_go = 0, dec_buf = 0, dec_small = 0;
reg   [5:0] dec_slot;
wire        dec_busy;
wire [26:0] dec_end;
wire        dec_empty;

reg         mark = 0;                         // pixels with this mark are valid
assign active = (st != S_IDLE) | draw_busy | job;

always @(posedge clk) begin
	dec_go <= 0; late <= 0;
	if (job && !draw_busy) job <= 0;          // taken by the drawing part this clock
	case (st)
	S_IDLE: ;
	// the copy goes on, always ahead of the reader (8 clocks per sprite, the reader needs 10)
	S_COPY: if (copy1 && ca1 == 13'd24) begin
		mark <= ~mark;
		num <= 0; ea <= 0; kept <= 0;
		st <= off ? S_IDLE : S_E0;
	end
	S_E0: begin ea <= {num[9:0], 2'd1}; st <= S_E1; end
	S_E1: begin s0 <= eq; ea <= {num[9:0], 2'd2}; st <= S_E2; end
	S_E2: begin s1 <= eq; ea <= {num[9:0], 2'd3}; st <= S_E3; end
	S_E3: begin s2 <= eq; st <= S_E4; end
	S_E4: begin s3 <= eq; st <= S_E5; end
	S_E5: begin
		if (joint[0]) begin xpos <= xpos + s2[15:0]; ypos <= ypos + s3[15:0]; end
		else begin xpos <= s2[15:0] + (flip[1] ? 16'd0 : scroll_x); ypos <= s3[15:0] + (flip[0] ? 16'd0 : scroll_y); end
		if (!joint[1]) colour <= s0[5:0];
		if (!joint[2]) begin from <= s1[26:0]; pri <= s0[7:6]; end
		else from <= endrom;
		st <= S_POS;
	end
	S_POS: begin
		if (!joint[0] && r[0][6]) begin
			xpos <= xpos + r[{2'b00, grp, 1'b0} + 5'd6];
			ypos <= ypos + r[{2'b00, grp, 1'b0} + 5'd7];
		end
		st <= S_POS2;
	end
	S_POS2:
		if (is16) begin
			if (hit != 0) begin slot <= hit_slot; st <= S_HIT; end
			// the place must not be in use
			else if (!job && !dec_busy && !(draw_busy && draw_small && draw_slot == next)) begin
				dec_small <= 1; dec_slot <= next; slot <= next; next <= next + 1'd1; dec_go <= 1;
				have16[next] <= 0; tag[next] <= from;
				st <= S_DEC;
			end
		end
		else if (kept && kept_from == from && kept_size == {s0[29:28], s0[25:24]}) begin
			endrom <= kept_end; empty <= kept_empty;
			st <= S_NEXT;
		end
		// the other buffer must not be in use
		else if (!job && !dec_busy && !(draw_busy && !draw_small && draw_buf == ~kept_buf)) begin
			dec_small <= 0; dec_buf <= ~kept_buf; dec_go <= 1; kept <= 0;
			st <= S_DEC;
		end
	S_HIT: begin endrom <= from + len[slot]; empty <= empty16[slot]; st <= S_NEXT; end
	S_DEC: if (!dec_go && !dec_busy) begin
		if (dec_small) begin have16[slot] <= 1; len[slot] <= 10'(dec_end - from); empty16[slot] <= dec_empty; end
		else begin kept <= 1; kept_from <= from; kept_size <= {s0[29:28], s0[25:24]}; kept_buf <= dec_buf; kept_end <= dec_end; kept_empty <= dec_empty; end
		endrom <= dec_end; empty <= dec_empty;
		st <= S_NEXT;
	end
	S_NEXT: if (!job) begin
		if (!empty) begin
			job <= 1; j_buf <= kept_buf; j_small <= is16; j_slot <= slot; j_x <= xpos; j_y <= ypos;
			j_w <= s0[25:24]; j_h <= s0[29:28]; j_fx <= s0[9]; j_fy <= s0[8]; j_col <= {pri, colour};
			j_zxm <= s0[23] ? 16'd0 : {s2[31:24], 8'd0}; j_zxs <= s0[23] ? s2[31:16] : {s2[23:16], 8'd0};
			j_zym <= s0[23] ? 16'd0 : {s3[31:24], 8'd0}; j_zys <= s0[23] ? s3[31:16] : {s3[23:16], 8'd0};
		end
		num <= num + 1'd1; ea <= {num[9:0] + 1'd1, 2'd0};
		st <= num == 11'd1023 ? S_IDLE : S_E0;
	end
	default: st <= S_IDLE;
	endcase
	if (start) begin late <= active; st <= S_COPY; job <= 0; end
	if (reset) begin st <= S_IDLE; have16 <= 0; end
end

// ======== unpacker: up to 2 single pixels or 4 equal ones per clock ========
reg [15:0] fifo[0:31];
reg  [5:0] wp, asked;
reg  [6:0] rp;
reg [19:0] page0, page;
reg  [5:0] waiting = 0;                       // words under way
always @(posedge clk) if (rom_valid) fifo[wp[4:0]] <= rom_data;
assign rom_addr = {4'b0011, page[16:0], 3'd0};

reg        dec = 0, drain = 0;
reg        primed;                            // the first 16 bytes are there
reg        first;                             // nothing asked for yet
reg  [7:0] cnt;
reg        lit;
reg  [7:0] val;
reg [12:0] size;                              // pixels still to come before this code
reg [11:0] pos;                               // place in the buffer
reg [26:0] eaten;
reg        some;
assign dec_busy  = dec | drain;
assign dec_end   = eaten;
assign dec_empty = ~some;

wire [5:0] used = asked - rp[6:1];
wire [6:0] have = {wp, 1'b0} - rp;            // bytes in the fifo
wire [5:0] rwn  = rp[6:1] + 1'd1;
wire [15:0] f0  = fifo[rp[5:1]], f1 = fifo[rwn[4:0]];
wire [7:0] b0   = rp[0] ? f0[15:8] : f0[7:0];
wire [7:0] b1   = rp[0] ? f1[7:0]  : f0[15:8];
wire [2:0] n    = (cnt == 0) ? 3'd0 : lit ? (have == 0 ? 3'd0 : (have == 1 || cnt == 1) ? 3'd1 : 3'd2) : (cnt < 8'd4 ? {1'b0, cnt[1:0]} : 3'd4);
wire       code = dec && primed && (cnt == 0) && (have >= 2) && (size != 0);
wire [7:0] p0   = lit ? b0 : val, p1 = lit ? b1 : val;
wire [7:0] code_n = {1'b0, b0[6:0]} + 8'd1;

always @(posedge clk) begin
	if (rom_ack) rom_req <= 0;
	waiting <= waiting + (rom_ack ? 6'd8 : 6'd0) - (rom_valid ? 6'd1 : 6'd0);
	if (rom_valid) begin wp <= wp + 1'd1; if (wp == 7) primed <= 1; end
	if (dec) begin
		if (code) begin
			cnt <= code_n; lit <= b0[7]; val <= b1;
			rp <= rp + (b0[7] ? 7'd1 : 7'd2); eaten <= eaten + (b0[7] ? 27'd1 : 27'd2);
			size <= size > code_n ? size - code_n : 13'd0;
		end
		else if (n != 0) begin
			cnt <= cnt - n; pos <= pos + n;
			if (lit) begin rp <= rp + n; eaten <= eaten + n; end
			if (p0 != 0 || (n != 1 && p1 != 0)) some <= 1;
		end
		if (size == 0 && cnt == n) begin dec <= 0; drain <= 1; end
		if (!rom_req && !rom_ack && (first || used <= 6'd24)) begin rom_req <= 1; first <= 0; asked <= asked + 6'd8; page <= page0; page0 <= page0 + 1'd1; end
	end
	if (drain && !rom_req && !rom_ack && waiting == 0) drain <= 0;
	if (dec_go) begin
		dec <= 1; drain <= 0; cnt <= 0; pos <= 0; some <= 0; eaten <= from;
		size <= 13'd256 * ({1'b0, s0[29:28]} + 3'd1) * ({1'b0, s0[25:24]} + 3'd1);
		primed <= 0; first <= 1; wp <= 0; asked <= 0; rp <= {3'd0, from[3:0]}; page0 <= from[23:4];
	end
	if (reset) begin dec <= 0; drain <= 0; end
end

// two buffers of 4096 pixels in four parts: 4 pixels side by side can be written and read at once
wire        w_on = dec && !code && n != 0;
wire  [9:0] ra[0:3];
wire        ra_buf;
wire  [7:0] q[0:3];
reg         small1;
generate genvar b;
for (b = 0; b < 4; b++) begin : part
	wire [1:0] o = 2'(b) - pos[1:0];
	wire [9:0] wa = pos[11:2] + {9'd0, 2'(b) < pos[1:0]};
	wire       we = w_on && {1'b0, o} < n;
	wire [7:0] wd = o == 0 ? p0 : p1, q_big, q_small;
	ram1r1w #(11, 8) big (.clk(clk), .we(we && !dec_small), .wa({dec_buf, wa}), .d(wd), .ra({ra_buf, ra[b]}), .q(q_big));
	ram1r1w #(12, 8) sml (.clk(clk), .we(we && dec_small && wa[9:6] == 0), .wa({dec_slot, wa[5:0]}), .d(wd), .ra({draw_slot, ra[b][5:0]}), .q(q_small));
	assign q[b] = small1 ? q_small : q_big;
end
endgenerate

// ======== drawing: 4 pixels of a sprite per clock ========
// Positions in 1/65536 pixels. No step is longer than a pixel, so 4 steps stay
// within 4 pixels of the sprite and 4 of the picture.
reg         run = 0, ready;
reg         buf_d, small_d, fx, fy;
reg   [5:0] slot_d;
reg   [1:0] w, h;
reg   [7:0] col;
reg  [16:0] zxs, zxd, zys, zyd;               // steps: sprite, picture
reg  [18:0] zxs3, zxd3;                       // three steps
reg  [22:0] xs, ys;                           // sprite
reg signed [27:0] xd, yd, xd0;                // picture
reg         newx, line_on;
assign draw_busy = run;
assign draw_buf  = buf_d;
assign draw_small = small_d;
assign draw_slot = slot_d;

wire [22:0] sx_end = {{1'b0, w} + 3'd1, 20'd0}, sy_end = {{1'b0, h} + 3'd1, 20'd0};
wire signed [27:0] xmax = 28'sd320 <<< 16, ymax = 28'sd240 <<< 16;
wire        y_in  = !yd[27] && yd < ymax;
wire        y_out = fy ? yd[27] : yd >= ymax; // nothing more to come
wire        x_out = fx ? xd[27] : xd >= xmax;
wire [22:0] xs_n  = xs + {4'd0, zxs, 2'd0};
wire [22:0] ys_n  = ys + {6'd0, zys};
wire signed [27:0] xd_n = fx ? xd - $signed({9'd0, zxd, 2'd0}) : xd + $signed({9'd0, zxd, 2'd0});
wire signed [27:0] yd_n = fy ? yd - $signed({11'd0, zyd}) : yd + $signed({11'd0, zyd});
wire        x_end = (xs_n >= sx_end) || x_out;

// the four steps: the first one that reaches a pixel of the picture draws it
wire [22:0] xs_i[0:3];
wire signed [27:0] xd_i[0:3];
wire [18:0] ds_i[0:3], dd_i[0:3];
wire  [3:0] v_i;
assign ds_i[0] = 0, ds_i[1] = {2'd0, zxs}, ds_i[2] = {1'b0, zxs, 1'b0}, ds_i[3] = zxs3;
assign dd_i[0] = 0, dd_i[1] = {2'd0, zxd}, dd_i[2] = {1'b0, zxd, 1'b0}, dd_i[3] = zxd3;
generate genvar i;
for (i = 0; i < 4; i++) begin : step
	assign xs_i[i] = xs + {4'd0, ds_i[i]};
	assign xd_i[i] = fx ? xd - $signed({9'd0, dd_i[i]}) : xd + $signed({9'd0, dd_i[i]});
	wire fresh;
	if (i == 0) assign fresh = newx; else assign fresh = xd_i[i][27:16] != xd_i[i-1][27:16];
	assign v_i[i] = fresh && xs_i[i] < sx_end && !xd_i[i][27] && xd_i[i] < xmax;
end
endgenerate

// sprite line * width
wire  [5:0] row = ys[21:16];
wire [11:0] base = w == 0 ? {2'd0, row, 4'd0} : w == 1 ? {1'd0, row, 5'd0} : w == 2 ? {1'd0, row, 5'd0} + {2'd0, row, 4'd0} : {row, 6'd0};
wire [11:0] at   = base + {6'd0, xs[21:16]};
assign ra_buf = buf_d;
assign ra[0] = at[11:2] + {9'd0, at[1:0] > 2'd0}, ra[1] = at[11:2] + {9'd0, at[1:0] > 2'd1}, ra[2] = at[11:2] + {9'd0, at[1:0] > 2'd2}, ra[3] = at[11:2];

// next stage: the pixels have been read
reg   [3:0] v1;
reg   [1:0] src[0:3];                         // part of the buffer
reg   [8:0] x1[0:3];
reg   [7:0] y1, col1;

always @(posedge clk) begin
	v1 <= 0;
	if (!run) begin
		if (job) begin
			run <= 1; ready <= 0; buf_d <= j_buf; small_d <= j_small; slot_d <= j_slot; w <= j_w; h <= j_h; fx <= j_fx; fy <= j_fy; col <= j_col;
			zxs <= 17'h10000 - j_zxm; zxd <= 17'h10000 - j_zxs; zys <= 17'h10000 - j_zym; zyd <= 17'h10000 - j_zys;
			xs <= 0; ys <= 0; newx <= 1; line_on <= 1;
			if ((j_zxm | j_zxs | j_zym | j_zys) != 0) begin
				xd <= {{2{j_x[15]}}, j_x, 10'd0}; xd0 <= {{2{j_x[15]}}, j_x, 10'd0};
				yd <= {{2{j_y[15]}}, j_y, 10'd0};
			end
			else begin
				// whole pixels. Turned round: the last pixel is the one before the position
				xd  <= {{2{j_x[15]}}, j_x[15:6], 16'd0} - (j_fx ? 28'h10000 : 28'd0);
				xd0 <= {{2{j_x[15]}}, j_x[15:6], 16'd0} - (j_fx ? 28'h10000 : 28'd0);
				yd  <= {{2{j_y[15]}}, j_y[15:6], 16'd0} - (j_fy ? 28'h10000 : 28'd0);
			end
		end
	end
	else if (!ready) begin ready <= 1; zxs3 <= {1'b0, zxs, 1'b0} + {2'd0, zxs}; zxd3 <= {1'b0, zxd, 1'b0} + {2'd0, zxd}; end
	else begin
		if (y_in && line_on) v1 <= v_i;
		// this line
		if (y_in && !x_end) begin
			xs <= xs_n; xd <= xd_n; newx <= xd_n[27:16] != xd_i[3][27:16];
		end
		else begin
			// next line of the picture
			xs <= 0; xd <= xd0; newx <= 1;
			ys <= ys_n; yd <= yd_n;
			line_on <= (yd_n[27:16] != yd[27:16]);
			if (ys_n >= sy_end || y_out) run <= 0;
			// only a step in between: go on at once, line_on stops the drawing
			if (yd_n[27:16] == yd[27:16]) begin xs <= sx_end; end
		end
	end
	for (int k = 0; k < 4; k++) begin src[k] <= base[1:0] + xs_i[k][17:16]; x1[k] <= xd_i[k][24:16]; end
	y1 <= yd[23:16]; col1 <= col; small1 <= small_d;
	if (start | reset) begin run <= 0; v1 <= 0; end
end

// global flip: the program sets the scroll registers to 319 and 239
wire [8:0] mx = r[4][14:6];
wire [7:0] my = r[2][13:6];
wire [7:0] dy = flip[0] ? my - y1 : y1;
wire [8:0] dx[0:3];
wire [7:0] val1[0:3];
wire [3:0] p;
generate genvar m;
for (m = 0; m < 4; m++) begin : pixel
	assign dx[m] = flip[1] ? mx - x1[m] : x1[m];
	assign val1[m] = q[src[m]];
	assign p[m] = v1[m] && val1[m] != 0;
end
endgenerate
function [14:0] place(input [7:0] y, input [6:0] x);    // 80 groups of 4 pixels per line
	place = {1'b0, y, 6'd0} + {3'b000, y, 4'd0} + {8'd0, x};
endfunction

// ======== picture memory: 4 x 19200 pixels, mark + 16 bits ========
reg  [14:0] da;
reg         rd1, rd2;
reg   [1:0] sel;
reg   [3:0] wipe;
wire [16:0] qp[0:3];
wire [16:0] qx = qp[sel];
always @(posedge clk) begin
	rd1 <= rd; rd2 <= rd1; wipe <= 0;
	if (rd) begin da <= place(rd_y, rd_x[8:2]); sel <= rd_x[1:0]; end
	if (rd2) begin
		rd_q <= qx[16] == mark ? qx[15:0] : 16'd0;
		wipe[sel] <= qx[16] != mark;
	end
end
generate genvar c;
for (c = 0; c < 4; c++) begin : pic
	reg         we;
	reg  [14:0] wa;
	reg  [16:0] wd;
	wire  [3:0] hit = {dx[3][1:0] == 2'(c), dx[2][1:0] == 2'(c), dx[1][1:0] == 2'(c), dx[0][1:0] == 2'(c)} & v1;
	wire  [1:0] g = hit[1] ? 2'd1 : hit[2] ? 2'd2 : hit[3] ? 2'd3 : 2'd0;
	always @(posedge clk) begin
		we <= (hit & p) != 0;
		wa <= place(dy, dx[g][8:2]);
		wd <= {mark, col1, val1[g]};
	end
	sprite_ram mem (.clk(clk), .we(we), .a(wa), .d(wd), .b(da), .web(wipe[c]), .qb(qp[c]));
end
endgenerate

endmodule
