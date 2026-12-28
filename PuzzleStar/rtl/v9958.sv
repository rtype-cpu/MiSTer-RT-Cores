//============================================================================
//  Yamaha V9958 video processor, the parts Puzzle Star and Sexy Boom use:
//  SCREEN 1, 5, 8, 10, 11 and 12, sprites of both kinds, scroll in both
//  directions, set adjust, palette, interrupts and all commands but SRCH and
//  LINE. Grown from the V9938 of our Super Free Kick core.
//
//  Time base: ce is the 21.477 MHz of the crystal, a line is 1368 of them and a
//  picture 262 lines. The memory accesses of the processor and of the commands
//  wait for the free places in the line; these places and the distances of the
//  commands are the ones measured on the chip by the openMSX project.
//
//  as_mame: does everything the way MAME 0.276 does it, for the comparison: the
//  commands run in one go at the start of a line with MAME's rates, the line is
//  drawn at its start, "busy" stops all other clocks meanwhile, SCREEN 8 to 12 do
//  not scroll sideways and their sprites have the fixed colours of SCREEN 8.
//  In the core this input is constant 0.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module v9958
(
	input             clk,         // 42.95 MHz or anything faster than ce
	input             ce,          // 21.477 MHz
	input             reset,
	input             as_mame,
	output            busy,
	input             pause,
	output reg        hold,        // everything but the picture stands still, for whole pictures: afterwards the chip is where it was

	input             wr, rd,      // one clock at the start of the access
	input       [1:0] port,
	input       [7:0] din,
	output reg  [7:0] dout,
	output            int_n,

	input             flip,        // whole picture by 180 degrees (not on the chip)
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync
);

localparam LINE = 11'd1368, LINES = 9'd262;

////////////////////   registers   ////////////////////

reg  [7:0] r[0:27];
reg  [7:0] cr[32:45];
reg  [7:0] cmd_first, pal_first;
reg        cmd_second, pal_second;
reg [13:0] latch;
reg  [8:0] pal[0:15], pal_line[0:15];
reg  [7:0] r7_line;

wire       mode_g4 = r[0][3:1] == 3'b011 && r[1][4:3] == 0;
wire       mode_g7 = r[0][3:1] == 3'b111 && r[1][4:3] == 0;
wire       planar  = r[0][3] & r[0][1] & r[1][4:3] == 0;       // SCREEN 7 and 8: even and odd bytes in two chips
wire       yjk = mode_g7 & r[25][3], yae = r[25][4];
wire       mode_g1 = r[0][3:1] == 3'b000 && r[1][4:3] == 0;
wire       mode_bmp = mode_g4 | (r[0][3] & r[1][4:3] == 0 & (r[0][2:1] != 2'b10));  // SCREEN 5 to 8

reg        f_flag, fh_flag, s5_flag, col_flag, vr, eo;
reg  [4:0] s5_num;
reg        ce_flag, tr_flag;       // command runs, ready for the next byte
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

always @(posedge clk) if (reset) hold <= 0; else if (tick && v_next == 0) hold <= pause;

wire signed [9:0] sl = $signed({1'b0, v}) - $signed({1'b0, v0});   // line of the display

////////////////////   memory, 128 KB   ////////////////////

reg  [16:0] va_a;
reg  [16:0] vb_a;
reg         vb_we;
reg   [7:0] vb_d;
wire  [7:0] vb_q;
wire [15:0] va_w;                  // both halves
reg         va_hi;
wire  [7:0] va_q = va_hi ? va_w[15:8] : va_w[7:0];
wire        fly_go;
reg         fly_run, fly_got;
reg  [15:0] fly_a;
reg         fly_hi;
wire [16:0] va_m = fly_run ? {1'b0, fly_a} : va_a;      // the picture goes first, the sprites wait
always @(posedge clk) va_hi <= va_m[16];
wire        go = ~(fly_run | fly_got);
vram vram (.clk(clk), .a_addr(va_m[15:0]), .a_dout(va_w), .b_addr(vb_a), .b_din(vb_d), .b_we(vb_we), .b_dout(vb_q));

// Free places in the line
wire disp_now = r[1][6] & ~vr;
wire [3:0] slots;
vdp_slots vdp_slots (.clk(clk), .h(h), .q(slots));     // {after another one, char, sprites off, sprites on}, plus screen off
wire slot_off;
vdp_slots_off vdp_slots_off (.clk(clk), .h(h), .q(slot_off));
wire spr_on  = ~r[8][1];
wire sel_off = mode_bmp & ~disp_now;
wire slot    = sel_off ? slot_off : !mode_bmp ? slots[2] : spr_on ? slots[0] : slots[1];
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
wire        go_cpu = !hold && acc == 0 && cpu_req && (as_mame || (ce && slot && !tight && cpu_wait == 0));
wire        go_cmd = !hold && acc == 0 && cmd_req && !go_cpu && (as_mame || (ce && slot && cmd_wait == 0));
wire        cmd_done = acc == 3 && !acc_cpu;

always @(posedge clk) begin
	vb_we <= 0;
	if (acc != 0 && !hold) acc <= acc + 1'd1;
	if (go_cpu) begin vb_a <= cpu_a; vb_we <= cpu_we; vb_d <= cpu_d; acc <= 2'd1; acc_cpu <= 1; end
	if (go_cmd) begin vb_a <= cmd_a; vb_we <= cmd_we; vb_d <= cmd_d; acc <= 2'd1; acc_cpu <= 0; end
	if (reset) acc <= 0;
end

////////////////////   ports   ////////////////////

function [16:0] place(input [16:0] a); place = planar ? {a[0], a[16:1]} : a; endfunction
wire [16:0] cpu_addr = place({r[14][2:0], latch});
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
		9: mask = 8'hbf; 10: mask = 8'h07; 11: mask = 8'h03; 14: mask = 8'h07; 15: mask = 8'h0f; 16: mask = 8'h0f; 17: mask = 8'hbf; 25: mask = 8'h7f; 26: mask = 8'h3f; 27: mask = 8'h07;
		default: mask = 8'hff;
	endcase
endfunction

wire       mode_old_differs = (w_num == 0 && (w_val[3:1] != r[0][3:1])) || (w_num == 1 && (w_val[4:3] != r[1][4:3]));
wire       w_mode = w_reg && mode_old_differs;

reg        hr;
reg  [7:0] status;
always @(*) case (r[15][3:0])
	0: status = {f_flag, s5_flag, col_flag, s5_num};
	1: status = {7'b0000010, fh_flag};
	2: status = {tr_flag, vr, hr, 1'b0, 2'b11, eo, ce_flag};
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
					cpu_req <= 1; cpu_we <= 0; cpu_a <= place({r[14][2:0], din[5:0], cmd_first}); cpu_wait <= 5'd17;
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

	if (w_reg && w_num < 28) begin
		r[w_num[4:0]] <= w_val & mask(w_num);
		if (w_num == (as_mame ? 6'd15 : 6'd16) && !(as_mame && r[15] == (w_val & 8'h0f))) pal_second <= 0;
	end

	if (reset) begin
		for (i = 0; i < 28; i = i + 1) r[i] <= 0;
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
wire use_src = op == 4'h9 || op == 4'hd || op == 4'he || op == 4'h4 || op == 4'ha;
wire use_dst = op == 4'h8 || op == 4'h9 || op == 4'h5 || op == 4'hb;
wire no_dst  = op == 4'h4 || op == 4'ha;             // POINT, LMCM
wire by_cpu  = op == 4'ha || op == 4'hb || op == 4'hf; // LMCM, LMMC, HMMC
wire is_ymmm = op == 4'he;
wire two     = op == 4'h9 || op == 4'hd;
wire [8:0] tx = is_byte && !mode_g7 ? (neg_x ? -9'd2 : 9'd2) : (neg_x ? -9'd1 : 9'd1);
wire [8:0] asx1 = asx + tx, adx1 = adx + tx;
wire       eol  = is_ymmm ? adx1[8] : (anx == 1 || (op != 4'ha && adx1[8]) || ((two || op == 4'ha) && asx1[8]));
wire       eoc  = ny == 1 || (neg_y && op != 4'ha && dy == 0) || (neg_y && (two || is_ymmm || op == 4'ha) && sy == 0);

wire [7:0] src_dot = mode_g7 ? src : {4'd0, asx[0] ? src[3:0] : src[7:4]};
wire [7:0] c_dot = op == 4'hb ? (mode_g7 ? cr[44] : {4'd0, cr[44][3:0]}) : use_src ? src_dot : cl;
wire [7:0] d_dot = mode_g7 ? dst : {4'd0, adx[0] ? dst[3:0] : dst[7:4]};
reg  [7:0] n_dot;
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
wire [7:0] n_byte = mode_g7 ? n_dot : adx[0] ? {dst[7:4], n_dot[3:0]} : {n_dot[3:0], dst[3:0]};
wire [16:0] src_a = mode_g7 ? {is_ymmm ? adx[0] : asx[0], sy[8:0], is_ymmm ? adx[7:1] : asx[7:1]} : {sy, is_ymmm ? adx[7:1] : asx[7:1]};
wire [16:0] dst_a = mode_g7 ? {adx[0], dy[8:0], adx[7:1]} : {dy, adx[7:1]};

reg [15:0] rate;                   // MAME's units for one step
always @(*) case ({op, r[8][1], r[1][6]})
	{4'hc, 2'd0}, {4'hc, 2'd2}: rate = 439;   {4'hc, 2'd1}: rate = 549;   {4'hc, 2'd3}: rate = 531;
	{4'h8, 2'd0}, {4'h8, 2'd2}: rate = 873;   {4'h8, 2'd1}: rate = 1135;  {4'h8, 2'd3}: rate = 1056;
	{4'he, 2'd0}, {4'he, 2'd2}: rate = 586;   {4'he, 2'd1}: rate = 952;   {4'he, 2'd3}: rate = 610;
	{4'hd, 2'd0}, {4'hd, 2'd2}: rate = 818;   {4'hd, 2'd1}: rate = 1111;  {4'hd, 2'd3}: rate = 854;
	{4'h9, 2'd0}, {4'h9, 2'd2}: rate = 1160;  {4'h9, 2'd1}: rate = 1599;  {4'h9, 2'd3}: rate = 1172;
	{4'hf, 2'd0}, {4'hf, 2'd2}: rate = 439;   {4'hf, 2'd1}: rate = 549;   {4'hf, 2'd3}: rate = 531;
	{4'ha, 2'd0}, {4'ha, 2'd2}, {4'hb, 2'd0}, {4'hb, 2'd2}: rate = 873;
	{4'ha, 2'd1}, {4'hb, 2'd1}: rate = 1135;  {4'ha, 2'd3}, {4'hb, 2'd3}: rate = 1056;
	default: rate = 1;
endcase
wire signed [15:0] left1 = left - $signed(rate);

// Distances between the memory accesses of a command on the chip
reg [7:0] d_start, d_loop, d_line;
always @(*) begin
	case (w_val[7:4])
		4'hc: d_start = 112; 4'hd, 4'he: d_start = 100; 4'h9: d_start = 64; 4'h4: d_start = 63; default: d_start = 88;
	endcase
	case (op)
		4'hc:    begin d_loop = 46; d_line = 46 + 58; end
		4'h8:    begin d_loop = 72; d_line = 72 + 58; end
		4'he:    begin d_loop = 36; d_line = 36 + 68; end
		default: begin d_loop = 60; d_line = 60 + 68; end
	endcase
end

wire supported = w_val[7:6] != 0 && w_val[7:4] != 4'h6 && w_val[7:4] != 4'h7;
reg  given;                        // the processor has written a byte, or taken one
reg  unsupported;                  // for the simulation

always @(posedge clk) begin
	unsupported <= 0;
	if (cmd_wait != 0 && ce && !hold) cmd_wait <= cmd_wait - 1'd1;
	if (as_mame && tick) left <= left <= 0 ? left + 16'sd13662 : 16'sd13662;

	if (!hold) case (cst)
		C_CHECK:
			if (by_cpu && !given) ;
			else if (by_cpu && as_mame) begin
				if (left > 0 && !tick) begin left <= left1; given <= 0; cst <= use_src ? C_SRC : use_dst ? C_DST : C_WRITE; end
			end
			else if (!as_mame) begin given <= 0; cst <= use_src ? C_SRC : use_dst ? C_DST : C_WRITE; end
			else if (left > 0 && !tick) begin
				left <= left1;
				if (left1 > 0) cst <= use_src ? C_SRC : use_dst ? C_DST : C_WRITE;
			end
		C_SRC:   begin cmd_req <= 1; cmd_we <= 0; cmd_a <= src_a; cst <= C_WAIT; cst_next <= C_SRC; end
		C_DST:   begin cmd_req <= 1; cmd_we <= 0; cmd_a <= dst_a; cst <= C_WAIT; cst_next <= C_DST; end
		C_WRITE: begin cmd_req <= 1; cmd_we <= 1; cmd_a <= dst_a; cmd_d <= !is_byte ? n_byte : op == 4'hc ? cl : op == 4'hf ? cr[44] : src; cst <= C_WAIT; cst_next <= C_WRITE; end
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
				C_SRC:   begin src <= vb_q; cst <= no_dst ? C_NEXT : use_dst ? C_DST : C_WRITE; end
				C_DST:   begin dst <= vb_q; cst <= C_WRITE; end
				default: cst <= C_NEXT;
			endcase
		end
		C_NEXT: begin
			cst <= C_CHECK;
			adx <= adx1; asx <= asx1; anx <= anx - 1'd1;
			if (no_dst) begin s7 <= src_dot; cr[44] <= src_dot; end
			if (by_cpu) tr_flag <= 1;
			if (op == 4'h4 || op == 4'h5) begin cst <= C_IDLE; ce_flag <= 0; end
			else if (eol) begin
				adx <= dx; asx <= sx; anx <= nx;
				ny <= ny - 1'd1;
				dy <= neg_y ? dy - 1'd1 : dy + 1'd1;
				if (two || is_ymmm || op == 4'ha) sy <= neg_y ? sy - 1'd1 : sy + 1'd1;
				if (eoc) begin
					cst <= C_IDLE; ce_flag <= 0;
					{cr[43][1:0], cr[42]} <= ny - 1'd1; cr[43][7:2] <= 0;
					if (op != 4'ha) begin {cr[39][1:0], cr[38]} <= neg_y ? dy - 1'd1 : dy + 1'd1; cr[39][7:2] <= 0; end
					if (two || is_ymmm || op == 4'ha) begin {cr[35][1:0], cr[34]} <= neg_y ? sy - 1'd1 : sy + 1'd1; cr[35][7:2] <= 0; end
				end
			end
		end
		default: ;
	endcase

	if (w_reg && w_num >= 32 && w_num < 46) begin
		cr[w_num] <= w_val;
		if (w_num == 44) begin s7 <= w_val; given <= 1; tr_flag <= 0; end
	end
	if (rd && port == 1 && r[15][3:0] == 7) begin given <= 1; tr_flag <= 0; end
	if (w_cmd && mode_bmp) begin
		given <= 1;
		op <= w_val[7:4]; lo <= w_val[3:0];
		sx <= {cr[33][0], cr[32]}; asx <= {cr[33][0], cr[32]};
		dx <= {cr[37][0], cr[36]}; adx <= {cr[37][0], cr[36]};
		sy <= {cr[35][1:0], cr[34]}; dy <= {cr[39][1:0], cr[38]};
		ny <= {cr[43][1:0], cr[42]};
		nx  <= w_val[7:6] == 2'b11 && !mode_g7 ? {1'b0, cr[41][1:0], cr[40][7:1]} : {cr[41][1:0], cr[40]};
		anx <= w_val[7:6] == 2'b11 && !mode_g7 ? {1'b0, cr[41][1:0], cr[40][7:1]} : {cr[41][1:0], cr[40]};
		neg_x <= cr[45][2]; neg_y <= cr[45][3];
		cl <= w_val[7:6] == 2'b11 || mode_g7 ? cr[44] : {4'd0, cr[44][3:0]};
		cmd_req <= 0;
		cmd_wait <= d_start - 8'd1 + extra;
		cst <= supported ? C_CHECK : C_IDLE;
		ce_flag <= supported;
		unsupported <= !supported && w_val[7:4] != 0;
	end
	if (as_mame && w_mode) begin cst <= C_IDLE; ce_flag <= 0; cmd_req <= 0; end
	if (reset) begin
		cst <= C_IDLE; ce_flag <= 0; cmd_req <= 0; cmd_wait <= 0; left <= 16'sd1; s7 <= 0; given <= 0; tr_flag <= 0;
		for (i = 32; i < 46; i = i + 1) cr[i] <= 0;
	end
end

wire cmd_active = cst != C_IDLE && !(cst == C_CHECK && left <= 0);

////////////////////   drawing a line   ////////////////////

// The picture is fetched while it is shown, the sprites in the blank before. With as_mame both at the start of the line
localparam D_IDLE = 4'd0, D_BMP = 4'd1, D_NAME = 4'd2, D_COL = 4'd3, D_PAT = 4'd4, D_EXP = 4'd5,
           D_Y = 4'd6, D_SC = 4'd7, D_SN = 4'd8, D_SX = 4'd9, D_SP0 = 4'd10, D_SP1 = 4'd11, D_DOTS = 4'd12, D_LAST = 4'd13;
reg  [3:0] dst_s;
reg  [1:0] dw;
reg        draw_wait, show, show_bmp;
wire       draw_start = draw_wait && !(as_mame && (cmd_active || cpu_req || acc != 0));
wire [7:0] line = flip ? shown_l[7:0] - 8'd1 - sl[7:0] : sl[7:0];
wire [7:0] line_s = line + r[23];                     // scrolled
wire       tp = r[8][5];

reg  [7:0] n;                                          // byte or character
reg  [7:0] ch, chc;
reg  [1:0] ex;
reg        lb_we;
reg  [6:0] lb_wa;                                      // two dots
reg [15:0] lb_wd;                                      // SCREEN 5: a byte, SCREEN 8: two

reg  [5:0] sp;                                         // sprite number
reg  [3:0] seen;
reg        cc0;
reg  [7:0] sc, sn, sxp;
reg [15:0] spat;
reg  [9:0] sxx;
reg  [5:0] dots;
wire       two_kind = r[0][3];               // sprite mode 2
wire [5:0] height = (r[1][1] ? 6'd16 : 6'd8) << r[1][0];
wire [7:0] sdiff = line_s - va_q - 8'd1;
reg  [7:0] sline;
wire [3:0] srow = r[1][0] ? sline[4:1] : sline[3:0];
wire [4:0] spc = two_kind ? sp[4:0] & {r[5][1:0], 3'b111} : sp[4:0];
// Addresses as the program sees them, place() puts them where they are in SCREEN 8
wire [16:0] attr = two_kind ? {r[11][1:0], r[5][7:2], 2'b00, sp[4:0], 2'b00} : {r[11][1:0], r[5], sp[4:0], 2'b00};
wire [16:0] pat  = {r[6][5:0], 11'd0} + {6'd0, (r[1][1] ? {sn[7:2], 2'b00} : sn), 3'd0} + {13'd0, srow};

// Fetching on the fly, 16 dots ahead because the fine scroll may need it when flipped
wire [10:0] h0 = 11'd258 + {{4{adj_x[4]}}, adj_x, 2'b00};
wire [10:0] hf = h - h0 + 11'd64;
assign      fly_go = show_bmp && !as_mame && ce && hf[2:0] == 0 && hf < 11'd1024;
reg   [6:0] fly_n;

// Two dots of the screen -> place in the memory. Registers 26 and 27 move the picture sideways, over two pages when
// register 25 says so
wire  [6:0] pair = as_mame ? n[6:0] : flip ? ~hf[9:3] : hf[9:3];
wire  [5:0] coarse = as_mame && mode_g7 ? 6'd0 : r[26][5:0];
wire  [7:0] col = {1'b0, pair} + {1'b0, coarse[4:0], 2'b00};
wire        page = r[25][0] && r[2][5] ? coarse[5] ^ col[7] : r[2][5];
wire  [7:0] bmp_y = line_s & {r[2][4:0], 3'b111};
wire [16:0] bmp_a = mode_g7 ? {1'b0, page, bmp_y, col[6:0]} : {r[2][6], page, bmp_y, col[6:0]};
wire  [7:0] g1_y = line - r[23];                      // as MAME, SCREEN 1 is only shown while starting

always @(posedge clk) begin
	lb_we <= 0;
	if (tick) begin draw_wait <= v_next < 9'd246; show <= 0; show_bmp <= 0; end
	if (go) begin
	if (dw != 0) dw <= dw - 1'd1;

	case (dst_s)
		D_IDLE: if (draw_start && !tick) begin
			draw_wait <= 0; n <= 0; sp <= 0; seen <= 0; cc0 <= 0; ex <= 0;
			if (r[1][6] && !vr && (mode_g4 || mode_g7 || mode_g1)) begin
				show <= 1; show_bmp <= mode_g4 | mode_g7;
				dw <= 2'd2;
				if (mode_g1)      begin dst_s <= D_NAME; va_a <= {r[2][6:0], 10'd0} + {7'd0, g1_y[7:3], 5'd0}; end
				else if (as_mame) begin dst_s <= D_BMP;  dw <= 2'd3; end
				else              begin dst_s <= D_Y;    va_a <= place({attr[16:7], 7'd0}); end
				if (r[8][1] && !as_mame && !mode_g1) dst_s <= D_IDLE;
			end
		end
		D_BMP: begin
			va_a <= bmp_a;
			if (dw == 0) begin
				lb_we <= 1; lb_wa <= n[6:0]; lb_wd <= mode_g7 ? va_w : {8'd0, va_q};
				n <= n + 1'd1; dw <= 2'd3;
				if (n == 127) begin dst_s <= r[8][1] ? D_IDLE : D_Y; va_a <= place({attr[16:7], 7'd0}); end
			end
		end
		D_NAME: if (dw == 0) begin ch <= va_q; va_a <= {r[10][2:0], r[3], 6'd0} + {12'd0, va_q[7:3]}; dw <= 2'd2; dst_s <= D_COL; end
		D_COL:  if (dw == 0) begin chc <= va_q; va_a <= {r[4][5:0], 11'd0} + {6'd0, ch, g1_y[2:0]}; dw <= 2'd2; dst_s <= D_PAT; end
		D_PAT:  if (dw == 0) begin ch <= va_q; ex <= 0; dst_s <= D_EXP; end
		D_EXP: begin
			lb_we <= 1; lb_wa <= {n[4:0], ex}; lb_wd <= {8'd0, ch[7] ? chc[7:4] : chc[3:0], ch[6] ? chc[7:4] : chc[3:0]};
			ch <= {ch[5:0], 2'b00}; ex <= ex + 1'd1;
			if (ex == 3) begin
				n <= n + 1'd1; dst_s <= D_NAME; dw <= 2'd2;
				va_a <= {r[2][6:0], 10'd0} + {7'd0, g1_y[7:3], n[4:0]} + 1'd1;
				if (n == 31) begin dst_s <= r[8][1] ? D_IDLE : D_Y; va_a <= place({attr[16:7], 7'd0}); end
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
					va_a <= two_kind ? place({r[11][1:0], r[5][7:3], 1'b0, spc, r[1][0] ? sdiff[4:1] : sdiff[3:0]}) : attr + 2'd3;
				end
			end
			else if (sp == 31) dst_s <= D_LAST;
			else begin sp <= sp + 1'd1; va_a <= place(attr + 3'd4); dw <= 2'd2; end
		end
		D_SC: if (dw == 0) begin
			sc <= va_q;
			seen <= seen + 1'd1;
			if (two_kind && va_q[6] && !cc0) begin                               // nothing to combine with
				if (sp == 31) dst_s <= D_LAST;
				else begin sp <= sp + 1'd1; va_a <= place(attr + 3'd4); dw <= 2'd2; dst_s <= D_Y; end
			end
			else begin
				cc0 <= 1; dst_s <= D_SN; va_a <= place(attr + 2'd2); dw <= 2'd2;
			end
		end
		D_SN:  if (dw == 0) begin sn <= va_q; va_a <= place(attr + 1'd1); dw <= 2'd2; dst_s <= D_SX; end
		D_SX:  if (dw == 0) begin sxp <= va_q; va_a <= place(pat); dw <= 2'd2; dst_s <= D_SP0; end
		D_SP0: if (dw == 0) begin spat[15:8] <= va_q; va_a <= place(pat + 5'd16); dw <= 2'd2; dst_s <= D_SP1; end
		D_SP1: if (dw == 0) begin
			spat[7:0] <= va_q; dots <= 0; dst_s <= D_DOTS;
			sxx <= {2'd0, sxp} - (sc[7] ? 10'd32 : 10'd0);
		end
		D_DOTS: begin
			dots <= dots + 1'd1; sxx <= sxx + 1'd1;
			if (!r[1][0] || dots[0]) spat <= {spat[14:0], 1'b0};
			if (dots == height - 1'd1) begin
				if (sp == 31) dst_s <= D_LAST;
				else begin sp <= sp + 1'd1; va_a <= place(attr + 3'd4); dw <= 2'd3; dst_s <= D_Y; end
			end
		end
		D_LAST: dst_s <= D_IDLE;
		default: dst_s <= D_IDLE;
	endcase

	end

	// bytes of the picture while it is shown
	fly_run <= fly_go; fly_got <= fly_run;
	if (fly_go) begin fly_a <= bmp_a[15:0]; fly_hi <= bmp_a[16]; fly_n <= pair; end
	if (fly_got) begin lb_we <= 1; lb_wa <= fly_n; lb_wd <= mode_g7 ? va_w : {8'd0, fly_hi ? va_w[15:8] : va_w[7:0]}; end
	if (reset) begin dst_s <= D_IDLE; draw_wait <= 0; show <= 0; show_bmp <= 0; fly_run <= 0; fly_got <= 0; end
end

assign spr_9th = go && dst_s == D_Y && dw == 0 && va_q != (two_kind ? 8'd216 : 8'd208) && sdiff < {2'd0, height} && seen == (two_kind ? 4'd8 : 4'd4);
assign spr_end = go && dst_s == D_LAST;
assign spr_num = sp[4:0];

assign busy = as_mame & (draw_wait | tick_d | dst_s != D_IDLE | cmd_active | cpu_req | acc != 0 | sd_v);

////////////////////   line buffers   ////////////////////

wire [10:0] hx = h - h0;
wire        in_x = hx < 11'd1024;
wire  [7:0] x  = flip ? ~hx[9:2] : hx[9:2];
wire  [2:0] fine = as_mame && mode_g7 ? 3'd0 : r[27][2:0];
wire  [8:0] xs = {1'b0, x} - {6'd0, fine};            // the dot of the picture after the fine scroll
wire        masked = xs[8] || (r[25][1] && x < 8 && !(as_mame && mode_g7));
wire [15:0] lb_q0, lb_q1;                             // four dots
wire  [7:0] sb_q;
dpram #(6, 16) line_buffer0 (.clk(clk), .a_addr(lb_wa[6:1]), .a_din(lb_wd), .a_we(lb_we & ~lb_wa[0]), .a_dout(), .b_addr(xs[7:2]), .b_dout(lb_q0));
dpram #(6, 16) line_buffer1 (.clk(clk), .a_addr(lb_wa[6:1]), .a_din(lb_wd), .a_we(lb_we &  lb_wa[0]), .a_dout(), .b_addr(xs[7:2]), .b_dout(lb_q1));

// Sprite dots: {drawn, collision mark, colour with CC=0 there, closed, colour}
reg        sd_v, sd_p;
reg  [7:0] sd_x;
wire       dot_v = go && dst_s == D_DOTS && sxx[9:8] == 0;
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
wire [15:0] lb_2 = xs[1] ? lb_q1 : lb_q0;
wire [3:0] bmp_dot = xs[0] ? lb_2[3:0] : lb_2[7:4];   // SCREEN 1 and 5
wire [7:0] cur     = xs[0] ? lb_2[15:8] : lb_2[7:0];  // SCREEN 8 to 12
wire       in_pic  = in_x && show && !masked;
wire       sprite  = in_x && show && sb_q[7];

// SCREEN 10 to 12: brightness for each dot, colour for four dots
wire signed [5:0] yk = {lb_q0[10:8], lb_q0[2:0]};
wire signed [5:0] yj = {lb_q1[10:8], lb_q1[2:0]};
wire        [4:0] yy = {cur[7:4], cur[3] & ~yae};
wire signed [8:0] y_r = $signed({4'd0, yy}) + yj;
wire signed [8:0] y_g = $signed({4'd0, yy}) + yk;
wire signed [9:0] y_b = ($signed({3'd0, yy, 2'b00}) + $signed({5'd0, yy}) - $signed({{3{yj[5]}}, yj, 1'b0}) - yk + (as_mame ? 10'sd0 : 10'sd2)) >>> 2;  // rounded on the chip
function [7:0] c5(input signed [9:0] v);
	reg [4:0] w;
	begin w = v < 0 ? 5'd0 : v > 31 ? 5'd31 : v[4:0]; c5 = {w, w[4:2]}; end
endfunction
function [7:0] c3(input [2:0] v); c3 = {v, v, v[2:1]}; endfunction
function [23:0] c333(input [8:0] v); c333 = {c3(v[8:6]), c3(v[5:3]), c3(v[2:0])}; endfunction
function [23:0] fixed(input [7:0] v); fixed = {c3(v[4:2]), c3(v[7:5]), c3({v[1:0], v[1] & v[0]})}; endfunction

reg  [8:0] g7_spr;                 // the sprite colours of SCREEN 8
always @(*) case (sb_q[3:0])
	0: g7_spr = 9'd0;    1: g7_spr = 9'd2;    2: g7_spr = 9'd192;  3: g7_spr = 9'd194;
	4: g7_spr = 9'd48;   5: g7_spr = 9'd50;   6: g7_spr = 9'd240;  7: g7_spr = 9'd242;
	8: g7_spr = 9'd482;  9: g7_spr = 9'd7;   10: g7_spr = 9'd448; 11: g7_spr = 9'd455;
	12: g7_spr = 9'd56; 13: g7_spr = 9'd63;  14: g7_spr = 9'd504; 15: g7_spr = 9'd511;
endcase

// An entry of the palette, or one of the colours that do not come from it. Colour 0 lets the border through unless
// register 8 says it is a colour, in SCREEN 8 to 12 it never does (MAME: always)
wire       see_through = ~tp && (!mode_g7 || as_mame);
wire       fixed_kind  = mode_g7 & (~yjk | as_mame);   // border and sprites
wire       use_pal = sprite ? !fixed_kind : in_pic ? !mode_g7 || (yjk && yae && cur[3]) : !fixed_kind;
wire [3:0] dot  = sprite ? sb_q[3:0] : !in_pic ? r7[3:0] : mode_g7 ? cur[7:4] : bmp_dot;
wire [3:0] dot1 = dot == 0 && see_through ? r7[3:0] : dot;
wire [23:0] other = sprite ? c333(g7_spr) : !in_pic ? fixed(r7) :
                    yjk ? {c5({y_r[8], y_r}), c5({y_g[8], y_g}), c5(y_b)} : fixed(cur == 0 && see_through ? r7 : cur);
wire [23:0] colour = use_pal ? c333(as_mame ? pal_line[dot1] : pal[dot1]) : other;

// The picture is shown where the set adjust of the games puts it
localparam [10:0] HSTART = 11'd262;
localparam  [8:0] VSTART = 9'd16;
wire [10:0] hw = h + 1'd1 - HSTART;
wire signed [6:0] ha = {$signed(h_adj), 3'b000};
wire signed [3:0] va = v_adj;
wire [10:0] hs0 = ha[6] ? LINE + {{4{ha[6]}}, ha} : {4'd0, ha};
wire [10:0] hs  = h >= hs0 ? h - hs0 : h + LINE - hs0;

always @(posedge clk) begin
	ce_pix <= 0;
	if (ce) hr <= !(hx < 11'd1024);
	if (ce && hx[1:0] == 3) begin
		ce_pix <= 1;
		rgb    <= colour;
		hblank <= !(hw < 11'd1024);
		vblank <= !(v >= VSTART && v < VSTART + 9'd212);
		hsync  <= hs < 11'd100;
		if (hs < 11'd4) vsync <= v >= 9'd246 + {{5{va[3]}}, va} && v < 9'd249 + {{5{va[3]}}, va};
	end
	if (reset) begin hblank <= 1; vblank <= 1; hsync <= 0; vsync <= 0; end
end

endmodule

//////////////////////////////////////////////////////////////////////////////

module vram                       // two times 64 KB, read together on one side
(
	input             clk,
	input      [15:0] a_addr,
	output reg [15:0] a_dout,
	input      [16:0] b_addr,
	input       [7:0] b_din,
	input             b_we,
	output      [7:0] b_dout
);
reg [7:0] mem0[0:65535];
reg [7:0] mem1[0:65535];
reg  [7:0] q0, q1;
reg        hi;
assign     b_dout = hi ? q1 : q0;
always @(posedge clk) begin a_dout <= {mem1[a_addr], mem0[a_addr]}; hi <= b_addr[16]; end
always @(posedge clk) begin
	if (b_we & ~b_addr[16]) begin mem0[b_addr[15:0]] <= b_din; q0 <= b_din; end
	else q0 <= mem0[b_addr[15:0]];
end
always @(posedge clk) begin
	if (b_we & b_addr[16]) begin mem1[b_addr[15:0]] <= b_din; q1 <= b_din; end
	else q1 <= mem1[b_addr[15:0]];
end
endmodule
