//============================================================================
//  Yamaha V9938 video processor, the parts Super Free Kick uses:
//  SCREEN 1 and SCREEN 5, sprites of both kinds, scroll, set adjust, palette,
//  interrupts and the commands HMMV LMMV HMMM YMMM LMMM PSET POINT STOP.
//
//  Time base: ce is the 21.477 MHz of the crystal, a line is 1368 of them and a
//  picture 262 lines. The memory accesses of the processor and of the commands
//  wait for the free places in the line; these places and the distances of the
//  commands are the ones measured on the chip by the openMSX project.
//
//  as_mame: does everything the way MAME 0.276 does it, for the comparison: the
//  commands run in one go at the start of a line with MAME's rates, the line is
//  drawn at its start, and "busy" stops all other clocks meanwhile. In the core
//  this input is constant 0.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module v9938
(
	input             clk,         // 42.95 MHz or anything faster than ce
	input             ce,          // 21.477 MHz
	input             reset,
	input             as_mame,
	input             hold,        // pause: the picture goes on, commands and flags stand still
	output            turn,        // once a picture, hold may only change after it
`ifdef SIM_FAST
	input       [2:0] given,       // the bits for blank and busy as MAME's program saw them
`endif
	output            busy,

	input             wr, rd,      // one clock at the start of the access
	input       [1:0] port,
	input       [7:0] din,
	output reg  [7:0] dout,
	output            int_n,

	input             flip,        // whole picture by 180 degrees (not on the chip)
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix,
	output reg  [8:0] rgb,
	output reg        hblank, vblank, hsync, vsync
);

localparam LINE = 11'd1368, LINES = 9'd262;

////////////////////   registers   ////////////////////

reg  [7:0] r[0:23];
reg  [7:0] cr[32:45];
reg  [7:0] cmd_first, pal_first;
reg        cmd_second, pal_second;
reg [13:0] latch;
reg  [8:0] pal[0:15], pal_line[0:15];
reg  [7:0] r7_line;

wire       mode_g4 = r[0][3:1] == 3'b011 && r[1][4:3] == 0;
wire       mode_g1 = r[0][3:1] == 3'b000 && r[1][4:3] == 0;
wire       mode_bmp = mode_g4 | (r[0][3] & r[1][4:3] == 0 & (r[0][2:1] != 2'b10));  // SCREEN 5 to 8

reg        f_flag, fh_flag, s5_flag, col_flag, vr, eo;
reg  [4:0] s5_num;
reg        ce_flag;                // command runs
`ifdef SIM_FAST
wire       ce_seen = given[2] ? given[0] : ce_flag;
wire       vr_seen = given[2] ? given[1] : vr;
`else
wire       ce_seen = ce_flag, vr_seen = vr;
`endif
reg  [7:0] s7;
assign     int_n = ~((f_flag & r[1][5]) | (fh_flag & r[0][4]));

wire signed [4:0] adj_x = r[18][3] ? 5'sd16 - $signed({1'b0, r[18][3:0]}) : -$signed({1'b0, r[18][3:0]});
wire signed [4:0] adj_y = r[18][7] ? 5'sd16 - $signed({1'b0, r[18][7:4]}) : -$signed({1'b0, r[18][7:4]});

////////////////////   counters   ////////////////////

reg [10:0] h;
reg  [8:0] v;
reg  [8:0] v0;                     // first displayed line
wire       tick = ce && h == LINE - 1'd1;
wire [8:0] v_next = v == LINES - 1'd1 ? 9'd0 : v + 1'd1;
wire [8:0] shown = r[9][7] ? 9'd212 : 9'd192;
reg  [8:0] shown_l;
wire signed [9:0] sl_next = $signed({1'b0, v_next}) - $signed({1'b0, v0});
reg        tick_d;
assign     turn = tick && v_next == 9'd250;

always @(posedge clk) begin
	tick_d <= tick;
	if (reset) begin h <= 0; v <= LINES - 1'd1; v0 <= 9'd26; shown_l <= 9'd192; end
	else if (ce) begin
		h <= tick ? 11'd0 : h + 1'd1;
		if (tick) begin
			v <= v_next;
			if (v_next == LINES - 1'd1) begin
				v0 <= (r[9][7] ? 9'd16 : 9'd26) + {{4{adj_y[4]}}, adj_y};
				shown_l <= shown;
			end
		end
	end
end

wire signed [9:0] sl = $signed({1'b0, v}) - $signed({1'b0, v0});   // line of the display

////////////////////   memory, 128 KB   ////////////////////

reg  [16:0] va_a, vb_a;
reg         vb_we;
reg   [7:0] vb_d;
wire  [7:0] va_q, vb_q;
vram vram (.clk(clk), .a_addr(va_a), .a_dout(va_q), .b_addr(vb_a), .b_din(vb_d), .b_we(vb_we), .b_dout(vb_q));

// Free places in the line
wire disp_now = r[1][6] & ~vr;
wire [4:0] slots;
vdp_slots vdp_slots (.clk(clk), .h(h), .q(slots));
wire spr_on  = ~r[8][1];
wire sel_off = mode_bmp & ~disp_now;
wire slot    = sel_off ? slots[4] : !mode_bmp ? slots[2] : spr_on ? slots[0] : slots[1];
wire tight   = mode_bmp & ~sel_off & ~spr_on & slots[3];
wire extra   = mode_bmp & ~sel_off & spr_on;

// Who gets it
reg         cpu_req, cpu_we;
reg   [7:0] cpu_d, ahead;
reg  [16:0] cpu_a;
reg   [4:0] cpu_wait;
reg         cmd_req, cmd_we;
reg  [16:0] cmd_a;
reg   [7:0] cmd_d;
reg   [7:0] cmd_wait;
reg   [1:0] acc;                   // access under way
reg         acc_cpu;
wire        go_cpu = acc == 0 && cpu_req && !hold && (as_mame || (ce && slot && !tight && cpu_wait == 0));
wire        go_cmd = acc == 0 && cmd_req && !hold && !go_cpu && (as_mame || (ce && slot && cmd_wait == 0));
wire        cmd_done = acc == 3 && !acc_cpu;

always @(posedge clk) begin
	vb_we <= 0;
	if (acc != 0) acc <= acc + 1'd1;
	if (go_cpu) begin vb_a <= cpu_a; vb_we <= cpu_we; vb_d <= cpu_d; acc <= 2'd1; acc_cpu <= 1; end
	if (go_cmd) begin vb_a <= cmd_a; vb_we <= cmd_we; vb_d <= cmd_d; acc <= 2'd1; acc_cpu <= 0; end
	if (reset) acc <= 0;
end

////////////////////   ports   ////////////////////

wire [16:0] cpu_addr = {r[14][2:0], latch};
wire        count_r14 = |r[0][3:2];

// A register is written directly (port 1) or through register 17 (port 3)
wire       w_dir = wr && port == 1 && cmd_second && din[7:6] == 2'b10;
wire       w_ind = wr && port == 3 && r[17][5:0] != 17;
wire       w_reg = w_dir | w_ind;
wire [5:0] w_num = w_dir ? din[5:0] : r[17][5:0];
wire [7:0] w_val = w_dir ? cmd_first : din;
wire       w_cmd = w_reg && w_num == 46;

function [7:0] mask(input [5:0] n);
	case (n)
		0: mask = 8'h7e;  1: mask = 8'h7b;  2: mask = 8'h7f;  4: mask = 8'h3f;  6: mask = 8'h3f;  8: mask = 8'hfb;
		9: mask = 8'hbf; 10: mask = 8'h07; 11: mask = 8'h03; 14: mask = 8'h07; 15: mask = 8'h0f; 16: mask = 8'h0f; 17: mask = 8'hbf;
		default: mask = 8'hff;
	endcase
endfunction

wire       mode_old_differs = (w_num == 0 && (w_val[3:1] != r[0][3:1])) || (w_num == 1 && (w_val[4:3] != r[1][4:3]));
wire       w_mode = w_reg && mode_old_differs;

reg        hr;
reg  [7:0] status;
always @(*) case (r[15][3:0])
	0: status = {f_flag, s5_flag, col_flag, s5_num};
	1: status = {7'd0, fh_flag};
	2: status = {from_cpu & ce_flag & ~have, vr_seen, hr, 1'b0, 2'b11, eo, ce_seen};
	4: status = 8'hfe;
	6: status = 8'hfc;
	7: status = s7;
	3, 5, 8, 9: status = 8'h00;
	default: status = 8'hff;
endcase

wire       spr_hit, spr_9th, spr_end;
wire [4:0] spr_num;

integer i;
always @(posedge clk) begin
	if (cpu_wait != 0 && ce && !hold) cpu_wait <= cpu_wait - 1'd1;
	if (go_cpu) cpu_req <= 0;
	if (acc == 3 && acc_cpu && !cpu_we) ahead <= vb_q;

	// start of a line
	if (tick) begin
		if (sl_next == 0) vr <= 0;
		else if (sl_next == $signed({1'b0, shown_l})) begin vr <= 1; if (!hold) f_flag <= 1; end
		if (hold) ;
		else if (sl_next >= 0 && sl_next <= (r[9][7] ? 10'sd234 : 10'sd244) && (sl_next[7:0] + r[23]) == r[19]) fh_flag <= 1;
		else if (!r[0][4]) fh_flag <= 0;
		if (v_next == 9'd246 && !hold) eo <= ~eo;
		r7_line <= r[7];
		for (i = 0; i < 16; i = i + 1) pal_line[i] <= pal[i];
	end

	if (spr_hit && !hold) col_flag <= 1;
	if (spr_9th && !s5_flag && !hold) begin s5_flag <= 1; s5_num <= spr_num; end
	if (spr_end && !s5_flag && !hold) s5_num <= spr_num;

	if (rd) case (port)
		0: begin
			dout <= ahead; cmd_second <= 0;
			cpu_req <= 1; cpu_we <= 0; cpu_a <= cpu_addr; cpu_wait <= 5'd17;
			latch <= latch + 1'd1; if (&latch && count_r14) r[14][2:0] <= r[14][2:0] + 1'd1;
		end
		1: begin
			dout <= status; cmd_second <= 0;
			if (r[15][3:0] == 0) {f_flag, s5_flag, col_flag} <= 0;
			if (r[15][3:0] == 1) fh_flag <= 0;
		end
		default: dout <= 8'hff;
	endcase

	if (wr) case (port)
		0: begin
			cmd_second <= 0;
			cpu_req <= 1; cpu_we <= 1; cpu_a <= cpu_addr; cpu_d <= din; cpu_wait <= 5'd17;
			if (!as_mame) ahead <= din;                // one buffer for both directions
			latch <= latch + 1'd1; if (&latch && count_r14) r[14][2:0] <= r[14][2:0] + 1'd1;
		end
		1: if (!cmd_second) begin cmd_first <= din; cmd_second <= 1; end
		else begin
			cmd_second <= 0;
			if (!din[7]) begin
				latch <= {din[5:0], cmd_first};
				if (!din[6]) begin                      // for reading: the first byte is fetched now
					cpu_req <= 1; cpu_we <= 0; cpu_a <= {r[14][2:0], din[5:0], cmd_first}; cpu_wait <= 5'd17;
					latch <= {din[5:0], cmd_first} + 1'd1;
					if (&{din[5:0], cmd_first} && count_r14) r[14][2:0] <= r[14][2:0] + 1'd1;
				end
			end
		end
		2: if (!pal_second) begin pal_first <= din; pal_second <= 1; end
		else begin
			pal_second <= 0;
			pal[r[16][3:0]] <= {pal_first[6:4], din[2:0], pal_first[2:0]};
			r[16][3:0] <= r[16][3:0] + 1'd1;
		end
		3: if (!r[17][7]) r[17][5:0] <= r[17][5:0] + 1'd1;
	endcase

	if (w_reg && w_num < 24) begin
		r[w_num[4:0]] <= w_val & mask(w_num);
		if (w_num == (as_mame ? 6'd15 : 6'd16) && !(as_mame && r[15] == (w_val & 8'h0f))) pal_second <= 0;
	end

	if (reset) begin
		for (i = 0; i < 24; i = i + 1) r[i] <= 0;
		{cmd_second, pal_second, f_flag, fh_flag, s5_flag, col_flag, vr, eo, cpu_req} <= 0;
		s5_num <= 0; latch <= 0; ahead <= 0; cpu_wait <= 0;
		pal[0]  <= 9'o000; pal[1]  <= 9'o000; pal[2]  <= 9'o161; pal[3]  <= 9'o373;   // red, green, blue
		pal[4]  <= 9'o117; pal[5]  <= 9'o237; pal[6]  <= 9'o511; pal[7]  <= 9'o267;
		pal[8]  <= 9'o711; pal[9]  <= 9'o733; pal[10] <= 9'o661; pal[11] <= 9'o664;
		pal[12] <= 9'o141; pal[13] <= 9'o625; pal[14] <= 9'o555; pal[15] <= 9'o777;
	end
end

////////////////////   commands   ////////////////////

localparam C_IDLE = 3'd0, C_CHECK = 3'd1, C_SRC = 3'd2, C_DST = 3'd3, C_WRITE = 3'd4, C_NEXT = 3'd5, C_WAIT = 3'd6;
reg  [2:0] cst, cst_next;
reg  [3:0] op, lo;
reg  [8:0] sx, dx, asx, adx;
reg  [9:0] sy, dy, nx, ny, anx;
reg        neg_x, neg_y;
reg  [7:0] cl, src, dst;
reg signed [15:0] left;            // MAME's units left in this line

wire is_byte = op[3:2] == 2'b11;                     // whole bytes, not dots
wire use_src = op == 4'h9 || op == 4'hd || op == 4'he || op == 4'h4;
wire use_dst = op == 4'h8 || op == 4'h9 || op == 4'h5 || op == 4'hb;
wire from_cpu = op == 4'hb || op == 4'hf;            // each dot or byte comes through register 44
reg  have;                                          // one is there
wire is_ymmm = op == 4'he;
wire two     = op == 4'h9 || op == 4'hd;
wire [8:0] tx = is_byte ? (neg_x ? -9'd2 : 9'd2) : (neg_x ? -9'd1 : 9'd1);
wire [8:0] asx1 = asx + tx, adx1 = adx + tx;
wire g5 = op == 4'hb && r[0][3:1] == 3'b100;          // 512 dots of two bits, set 2 writes a line of text with it before the picture is on
wire       eol  = g5 ? (anx == 1 || (neg_x ? adx == 0 : &adx)) : is_ymmm ? adx1[8] : (anx == 1 || adx1[8] || (two && asx1[8]));
wire       eoc  = ny == 1 || (neg_y && dy == 0) || (neg_y && (two || is_ymmm) && sy == 0);

wire [3:0] src_dot = asx[0] ? src[3:0] : src[7:4];
wire [3:0] c_dot = use_src ? src_dot : g5 ? {2'd0, cl[1:0]} : cl[3:0];
wire [2:0] g5_at = {~adx[1:0], 1'b0};
wire [3:0] d_dot = g5 ? {2'd0, dst[g5_at +: 2]} : adx[0] ? dst[3:0] : dst[7:4];
reg  [3:0] n_dot;
always @(*) begin
	case (lo[2:0])
		0: n_dot = c_dot;
		1: n_dot = d_dot & c_dot;
		2: n_dot = d_dot | c_dot;
		3: n_dot = d_dot ^ c_dot;
		4: n_dot = ~c_dot;
		default: n_dot = d_dot;
	endcase
	if (lo[3] && c_dot == 0) n_dot = d_dot;
end
wire [7:0] n_byte = g5 ? (dst & ~(8'd3 << g5_at)) | ({6'd0, n_dot[1:0]} << g5_at) : adx[0] ? {dst[7:4], n_dot} : {n_dot, dst[3:0]};

reg [15:0] rate;                   // MAME's units for one step
always @(*) case ({op, r[8][1], r[1][6]})
	{4'hc, 2'd0}, {4'hc, 2'd2}, {4'hf, 2'd0}, {4'hf, 2'd2}: rate = 439;   {4'hc, 2'd1}, {4'hf, 2'd1}: rate = 549;   {4'hc, 2'd3}, {4'hf, 2'd3}: rate = 531;
	{4'h8, 2'd0}, {4'h8, 2'd2}, {4'hb, 2'd0}, {4'hb, 2'd2}: rate = 873;   {4'h8, 2'd1}, {4'hb, 2'd1}: rate = 1135;  {4'h8, 2'd3}, {4'hb, 2'd3}: rate = 1056;
	{4'he, 2'd0}, {4'he, 2'd2}: rate = 586;   {4'he, 2'd1}: rate = 952;   {4'he, 2'd3}: rate = 610;
	{4'hd, 2'd0}, {4'hd, 2'd2}: rate = 818;   {4'hd, 2'd1}: rate = 1111;  {4'hd, 2'd3}: rate = 854;
	{4'h9, 2'd0}, {4'h9, 2'd2}: rate = 1160;  {4'h9, 2'd1}: rate = 1599;  {4'h9, 2'd3}: rate = 1172;
	default: rate = 1;
endcase
wire signed [15:0] left1 = left - $signed(rate);

// Distances between the memory accesses of a command on the chip
reg [7:0] d_start, d_loop, d_line;
always @(*) begin
	case (w_val[7:4])
		4'hc, 4'hf: d_start = 112; 4'hd, 4'he: d_start = 100; 4'h9: d_start = 64; 4'h4: d_start = 63; default: d_start = 88;
	endcase
	case (op)
		4'hc, 4'hf: begin d_loop = 46; d_line = 46 + 58; end
		4'h8, 4'hb: begin d_loop = 72; d_line = 72 + 58; end
		4'he:    begin d_loop = 36; d_line = 36 + 68; end
		default: begin d_loop = 60; d_line = 60 + 68; end
	endcase
end

wire supported = w_val[7:4] == 4'hc || w_val[7:4] == 4'hd || w_val[7:4] == 4'he || w_val[7:4] == 4'h8 || w_val[7:4] == 4'h9 || w_val[7:4] == 4'h5 || w_val[7:4] == 4'h4 || w_val[7:4] == 4'hb || w_val[7:4] == 4'hf;
reg  unsupported;                  // for the simulation

always @(posedge clk) begin
	unsupported <= 0;
	if (cmd_wait != 0 && ce && !hold) cmd_wait <= cmd_wait - 1'd1;
	if (as_mame && tick) left <= left <= 0 ? left + 16'sd13662 : 16'sd13662;

	case (cst)
		C_CHECK:
			if (from_cpu && !have) ;
			else if (from_cpu && (!as_mame || (left > 0 && !tick))) begin
				have <= 0; cl <= is_byte ? cr[44] : {4'd0, cr[44][3:0]};
				if (as_mame) left <= left1;
				cst <= use_dst ? C_DST : C_WRITE;
			end
			else if (from_cpu) ;
			else if (!as_mame) cst <= use_src ? C_SRC : use_dst ? C_DST : C_WRITE;
			else if (left > 0 && !tick) begin
				left <= left1;
				if (left1 > 0) cst <= use_src ? C_SRC : use_dst ? C_DST : C_WRITE;
			end
		C_SRC:   begin cmd_req <= 1; cmd_we <= 0; cmd_a <= {sy, is_ymmm ? adx[7:1] : asx[7:1]}; cst <= C_WAIT; cst_next <= C_SRC; end
		C_DST:   begin cmd_req <= 1; cmd_we <= 0; cmd_a <= {dy, g5 ? adx[8:2] : adx[7:1]}; cst <= C_WAIT; cst_next <= C_DST; end
		C_WRITE: begin cmd_req <= 1; cmd_we <= 1; cmd_a <= {dy, g5 ? adx[8:2] : adx[7:1]}; cmd_d <= !is_byte ? n_byte : op[1:0] == 0 || from_cpu ? cl : src; cst <= C_WAIT; cst_next <= C_WRITE; end
		C_WAIT: begin
			if (go_cmd) begin
				cmd_req <= 0;
				case (cst_next)
					C_SRC:   cmd_wait <= (use_dst ? 8'd32 : 8'd24) - 8'd1 + extra;
					C_DST:   cmd_wait <= 8'd24 - 8'd1 + extra;
					default: cmd_wait <= (eol ? d_line : d_loop) - 8'd1 + extra;
				endcase
			end
			if (cmd_done) case (cst_next)
				C_SRC:   begin src <= vb_q; cst <= op == 4'h4 ? C_NEXT : use_dst ? C_DST : C_WRITE; end
				C_DST:   begin dst <= vb_q; cst <= C_WRITE; end
				default: cst <= C_NEXT;
			endcase
		end
		C_NEXT: begin
			cst <= C_CHECK;
			adx <= adx1; asx <= asx1; anx <= anx - 1'd1;
			if (op == 4'h4) begin s7 <= {4'd0, src_dot}; cr[44] <= {4'd0, src_dot}; end
			if (op == 4'h4 || op == 4'h5) begin cst <= C_IDLE; ce_flag <= 0; end
			else if (eol) begin
				adx <= dx; asx <= sx; anx <= nx;
				ny <= ny - 1'd1;
				dy <= neg_y ? dy - 1'd1 : dy + 1'd1;
				if (two || is_ymmm) sy <= neg_y ? sy - 1'd1 : sy + 1'd1;
				if (eoc) begin
					cst <= C_IDLE; ce_flag <= 0;
					{cr[43][1:0], cr[42]} <= ny - 1'd1; cr[43][7:2] <= 0;
					{cr[39][1:0], cr[38]} <= neg_y ? dy - 1'd1 : dy + 1'd1; cr[39][7:2] <= 0;
					if (two || is_ymmm) begin {cr[35][1:0], cr[34]} <= neg_y ? sy - 1'd1 : sy + 1'd1; cr[35][7:2] <= 0; end
				end
			end
		end
		default: ;
	endcase

	if (w_reg && w_num >= 32 && w_num < 46) begin
		cr[w_num] <= w_val;
		if (w_num == 44) begin s7 <= w_val; have <= 1; end
	end
	if (w_cmd && mode_bmp) begin
		op <= w_val[7:4]; lo <= w_val[3:0];
		sx <= {cr[33][0], cr[32]}; asx <= {cr[33][0], cr[32]};
		dx <= {cr[37][0], cr[36]}; adx <= {cr[37][0], cr[36]};
		sy <= {cr[35][1:0], cr[34]}; dy <= {cr[39][1:0], cr[38]};
		ny <= {cr[43][1:0], cr[42]};
		nx  <= w_val[7:6] == 2'b11 ? {1'b0, cr[41][1:0], cr[40][7:1]} : {cr[41][1:0], cr[40]};
		anx <= w_val[7:6] == 2'b11 ? {1'b0, cr[41][1:0], cr[40][7:1]} : {cr[41][1:0], cr[40]};
		neg_x <= cr[45][2]; neg_y <= cr[45][3];
		cl <= w_val[7:6] == 2'b11 ? cr[44] : {4'd0, cr[44][3:0]};
		if (as_mame) have <= 1;
		cmd_req <= 0;
		cmd_wait <= d_start - 8'd1 + extra;
		cst <= supported ? C_CHECK : C_IDLE;
		ce_flag <= supported;
		unsupported <= !supported && w_val[7:4] != 0;
	end
	if (as_mame && w_mode) begin cst <= C_IDLE; ce_flag <= 0; cmd_req <= 0; end
	if (reset) begin
		cst <= C_IDLE; ce_flag <= 0; cmd_req <= 0; cmd_wait <= 0; left <= 16'sd1; s7 <= 0; have <= 0;
		for (i = 32; i < 46; i = i + 1) cr[i] <= 0;
	end
end

wire cmd_active = cst != C_IDLE && !(cst == C_CHECK && (left <= 0 || (from_cpu && !have)));

////////////////////   drawing a line   ////////////////////

// The picture is fetched while it is shown, the sprites in the blank before. With as_mame both at the start of the line
localparam D_IDLE = 4'd0, D_BMP = 4'd1, D_NAME = 4'd2, D_COL = 4'd3, D_PAT = 4'd4, D_EXP = 4'd5,
           D_Y = 4'd6, D_SC = 4'd7, D_SN = 4'd8, D_SX = 4'd9, D_SP0 = 4'd10, D_SP1 = 4'd11, D_DOTS = 4'd12, D_LAST = 4'd13;
reg  [3:0] dst_s;
reg  [1:0] dw;
reg        draw_wait, show, show_g4;
wire       draw_start = draw_wait && !(as_mame && (cmd_active || cpu_req || acc != 0));
wire [7:0] line = flip ? shown_l[7:0] - 8'd1 - sl[7:0] : sl[7:0];
wire [7:0] line_s = line + r[23];                     // scrolled
wire       tp = r[8][5];

reg  [7:0] n;                                          // byte or character
reg  [7:0] ch, chc;
reg  [1:0] ex;
reg        lb_we;
reg  [6:0] lb_wa;
reg  [7:0] lb_wd;

reg  [5:0] sp;                                         // sprite number
reg  [3:0] seen;
reg        cc0;
reg  [7:0] sc, sn, sxp;
reg [15:0] spat;
reg  [9:0] sxx;
reg  [5:0] dots;
wire       two_kind = mode_g4 | r[0][3];               // sprite mode 2
wire [5:0] height = (r[1][1] ? 6'd16 : 6'd8) << r[1][0];
wire [7:0] sdiff = line_s - va_q - 8'd1;
reg  [7:0] sline;
wire [3:0] srow = r[1][0] ? sline[4:1] : sline[3:0];
wire [4:0] spc = two_kind ? sp[4:0] & {r[5][1:0], 3'b111} : sp[4:0];
wire [16:0] attr = two_kind ? {r[11][1:0], r[5][7:2], 2'b00, sp[4:0], 2'b00} : {r[11][1:0], r[5], sp[4:0], 2'b00};
wire [16:0] pat  = {r[6][5:0], 11'd0} + {6'd0, (r[1][1] ? {sn[7:2], 2'b00} : sn), 3'd0} + {13'd0, srow};

// Fetching on the fly
wire [10:0] h0 = 11'd258 + {{4{adj_x[4]}}, adj_x, 2'b00};
wire [10:0] hf = h - h0 + 11'd16;                     // 16 ahead of the dot
wire        fly = show_g4 && !as_mame && ce && hf[2:0] == 0 && hf < 11'd1024;
reg   [1:0] flyw;
reg   [6:0] fly_n;
wire  [6:0] fly_i = flip ? ~hf[9:3] : hf[9:3];

wire [16:0] bmp_base = {r[2][6:5], line_s & {r[2][4:0], 3'b111}, 7'd0};
wire  [7:0] g1_y = line - r[23];                      // as MAME, SCREEN 1 is only shown while starting

always @(posedge clk) begin
	lb_we <= 0;
	if (tick) begin draw_wait <= v_next < 9'd246; show <= 0; show_g4 <= 0; end
	if (dw != 0) dw <= dw - 1'd1;

	case (dst_s)
		D_IDLE: if (draw_start && !tick) begin
			draw_wait <= 0; n <= 0; sp <= 0; seen <= 0; cc0 <= 0; ex <= 0;
			if (r[1][6] && !vr && (mode_g4 || mode_g1)) begin
				show <= 1; show_g4 <= mode_g4;
				dw <= 2'd2;
				if (mode_g1)      begin dst_s <= D_NAME; va_a <= {r[2][6:0], 10'd0} + {7'd0, g1_y[7:3], 5'd0}; end
				else if (as_mame) begin dst_s <= D_BMP;  va_a <= bmp_base; end
				else              begin dst_s <= D_Y;    va_a <= attr & {10'h3ff, 7'd0}; end
				if (r[8][1] && !as_mame && mode_g4) dst_s <= D_IDLE;
			end
		end
		D_BMP: if (dw == 0) begin
			lb_we <= 1; lb_wa <= n[6:0]; lb_wd <= va_q;
			n <= n + 1'd1; va_a <= bmp_base + {10'd0, n[6:0]} + 1'd1; dw <= 2'd2;
			if (n == 127) begin dst_s <= r[8][1] ? D_IDLE : D_Y; va_a <= {attr[16:7], 7'd0}; end
		end
		D_NAME: if (dw == 0) begin ch <= va_q; va_a <= {r[10][2:0], r[3], 6'd0} + {12'd0, va_q[7:3]}; dw <= 2'd2; dst_s <= D_COL; end
		D_COL:  if (dw == 0) begin chc <= va_q; va_a <= {r[4][5:0], 11'd0} + {6'd0, ch, g1_y[2:0]}; dw <= 2'd2; dst_s <= D_PAT; end
		D_PAT:  if (dw == 0) begin ch <= va_q; ex <= 0; dst_s <= D_EXP; end
		D_EXP: begin
			lb_we <= 1; lb_wa <= {n[4:0], ex}; lb_wd <= {ch[7] ? chc[7:4] : chc[3:0], ch[6] ? chc[7:4] : chc[3:0]};
			ch <= {ch[5:0], 2'b00}; ex <= ex + 1'd1;
			if (ex == 3) begin
				n <= n + 1'd1; dst_s <= D_NAME; dw <= 2'd2;
				va_a <= {r[2][6:0], 10'd0} + {7'd0, g1_y[7:3], n[4:0]} + 1'd1;
				if (n == 31) begin dst_s <= r[8][1] ? D_IDLE : D_Y; va_a <= {attr[16:7], 7'd0}; end
			end
		end

		// sprites
		D_Y: if (dw == 0) begin
			sline <= sdiff;
			if (va_q == (two_kind ? 8'd216 : 8'd208)) dst_s <= D_LAST;
			else if (sdiff < {2'd0, height}) begin
				if (seen == (two_kind ? 4'd8 : 4'd4)) dst_s <= D_IDLE;          // reported by spr_9th
				else begin
					dst_s <= D_SC; dw <= 2'd2;
					va_a <= two_kind ? {r[11][1:0], r[5][7:3], 1'b0, spc, 4'd0} + {13'd0, r[1][0] ? sdiff[4:1] : sdiff[3:0]} : attr + 2'd3;
				end
			end
			else if (sp == 31) dst_s <= D_LAST;
			else begin sp <= sp + 1'd1; va_a <= attr + 3'd4; dw <= 2'd2; end
		end
		D_SC: if (dw == 0) begin
			sc <= va_q;
			seen <= seen + 1'd1;
			if (two_kind && va_q[6] && !cc0) begin                               // nothing to combine with
				if (sp == 31) dst_s <= D_LAST;
				else begin sp <= sp + 1'd1; va_a <= attr + 3'd4; dw <= 2'd2; dst_s <= D_Y; end
			end
			else begin
				cc0 <= 1; dst_s <= D_SN; va_a <= attr + 2'd2; dw <= 2'd2;
			end
		end
		D_SN:  if (dw == 0) begin sn <= va_q; va_a <= attr + 1'd1; dw <= 2'd2; dst_s <= D_SX; end
		D_SX:  if (dw == 0) begin sxp <= va_q; va_a <= pat; dw <= 2'd2; dst_s <= D_SP0; end
		D_SP0: if (dw == 0) begin spat[15:8] <= va_q; va_a <= pat + 5'd16; dw <= 2'd2; dst_s <= D_SP1; end
		D_SP1: if (dw == 0) begin
			spat[7:0] <= va_q; dots <= 0; dst_s <= D_DOTS;
			sxx <= {2'd0, sxp} - (sc[7] ? 10'd32 : 10'd0);
		end
		D_DOTS: begin
			dots <= dots + 1'd1; sxx <= sxx + 1'd1;
			if (!r[1][0] || dots[0]) spat <= {spat[14:0], 1'b0};
			if (dots == height - 1'd1) begin
				if (sp == 31) dst_s <= D_LAST;
				else begin sp <= sp + 1'd1; va_a <= attr + 3'd4; dw <= 2'd3; dst_s <= D_Y; end
			end
		end
		D_LAST: dst_s <= D_IDLE;
		default: dst_s <= D_IDLE;
	endcase

	// bytes of the picture while it is shown
	if (fly) begin va_a <= bmp_base + {10'd0, fly_i}; fly_n <= fly_i; flyw <= 2'd3; end
	else if (flyw != 0) begin
		flyw <= flyw - 1'd1;
		if (flyw == 1) begin lb_we <= 1; lb_wa <= fly_n; lb_wd <= va_q; end
	end
	if (reset) begin dst_s <= D_IDLE; draw_wait <= 0; show <= 0; show_g4 <= 0; flyw <= 0; end
end

assign spr_9th = dst_s == D_Y && dw == 0 && va_q != (two_kind ? 8'd216 : 8'd208) && sdiff < {2'd0, height} && seen == (two_kind ? 4'd8 : 4'd4);
assign spr_end = dst_s == D_LAST;
assign spr_num = sp[4:0];

assign busy = as_mame & (draw_wait | tick_d | dst_s != D_IDLE | cmd_active | cpu_req | acc != 0 | sd_v);

////////////////////   line buffers   ////////////////////

wire [10:0] hx = h - h0;
wire        in_x = hx < 11'd1024;
wire  [7:0] x  = flip ? ~hx[9:2] : hx[9:2];
wire  [7:0] lb_q, sb_q;
dpram #(7, 8) line_buffer (.clk(clk), .a_addr(lb_wa), .a_din(lb_wd), .a_we(lb_we), .a_dout(), .b_addr(x[7:1]), .b_dout(lb_q));

// Sprite dots: {drawn, collision mark, colour with CC=0 there, closed, colour}
reg        sd_v, sd_p;
reg  [7:0] sd_x;
wire       dot_v = dst_s == D_DOTS && sxx[9:8] == 0;
always @(posedge clk) begin sd_v <= dot_v; sd_p <= spat[15]; sd_x <= sxx[7:0]; end

reg  [7:0] s_new;
reg        s_hit;
always @(*) begin
	s_new = sb_q; s_hit = 0;
	if (two_kind) begin
		if (sd_p && !sb_q[4]) begin
			if (sc[3:0] != 0 || tp) begin
				if (!sc[6]) begin if (sb_q[5]) s_new[4] = 1; else s_new = s_new | {4'b0010, sc[3:0]}; end
				else s_new = s_new | {4'b0000, sc[3:0]};
				s_new[7] = 1;
			end
		end
		else if (!sc[6] && sb_q[5]) s_new[4] = 1;
		if (sc[6:5] == 0 && sd_p) begin if (s_new[6]) s_hit = 1; else s_new[6] = 1; end
	end
	else if (sd_p) begin
		if (sb_q[6]) s_hit = 1;
		if (!sb_q[7]) s_new = (sc[3:0] != 0 || tp) ? s_new | {4'b1100, sc[3:0]} : s_new | 8'h40;
	end
end
assign spr_hit = sd_v & s_hit;

wire       sb_clear = ce && in_x && hx[1:0] == 3;
dpram #(8, 8) sprite_buffer
(
	.clk(clk), .a_addr(sd_v ? sd_x : x), .a_din(sd_v ? s_new : 8'd0), .a_we(sd_v | sb_clear), .a_dout(),
	.b_addr(dst_s == D_DOTS ? sxx[7:0] : x), .b_dout(sb_q)
);

////////////////////   dots out   ////////////////////

wire [7:0] r7 = as_mame ? r7_line : r[7];
wire [3:0] bmp_dot = x[0] ? lb_q[3:0] : lb_q[7:4];
wire [3:0] dot  = !(in_x && show) ? r7[3:0] : sb_q[7] ? sb_q[3:0] : bmp_dot;
wire [3:0] dot1 = (dot == 0 && !tp) ? r7[3:0] : dot;

// The picture is shown where the set adjust of the game puts it: 2 dots left and 2 lines up
localparam [10:0] HSTART = 11'd254;
localparam  [8:0] VSTART = 9'd14;
wire [10:0] hw = h + 1'd1 - HSTART;
// Another position is taken over once a picture, far from both syncs, so that no sync pulse is ever cut
reg  [3:0] h_use = 0, v_use = 0;
always @(posedge clk) if (reset || (ce && v == 9'd100 && h == 11'd684)) {h_use, v_use} <= {h_adj, v_adj};
wire signed [6:0] ha = {$signed(h_use), 3'b000};
wire signed [3:0] va = v_use;
wire [10:0] hs0 = ha[6] ? LINE + {{4{ha[6]}}, ha} : {4'd0, ha};
wire [10:0] hs  = h >= hs0 ? h - hs0 : h + LINE - hs0;

always @(posedge clk) begin
	ce_pix <= 0;
	if (ce) hr <= !(hx < 11'd1024);
	if (ce && hx[1:0] == 3) begin
		ce_pix <= 1;
		rgb    <= as_mame ? pal_line[dot1] : pal[dot1];
		hblank <= !(hw < 11'd1024);
		vblank <= !(v >= VSTART && v < VSTART + 9'd212);
		hsync  <= hs < 11'd100;
		if (hs < 11'd4) vsync <= v >= 9'd246 + {{5{va[3]}}, va} && v < 9'd249 + {{5{va[3]}}, va};
	end
	if (reset) begin hblank <= 1; vblank <= 1; hsync <= 0; vsync <= 0; end
end

endmodule

//////////////////////////////////////////////////////////////////////////////

module vram
(
	input             clk,
	input      [16:0] a_addr,
	output reg  [7:0] a_dout,
	input      [16:0] b_addr,
	input       [7:0] b_din,
	input             b_we,
	output reg  [7:0] b_dout
);
(* ramstyle = "no_rw_check" *) reg [7:0] mem[0:131071];
always @(posedge clk) a_dout <= mem[a_addr];
always @(posedge clk) begin
	if (b_we) mem[b_addr] <= b_din;
	b_dout <= mem[b_addr];
end
endmodule
