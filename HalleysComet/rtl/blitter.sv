//============================================================================
//  Taito Halley's Comet board: picture memory and the circuit that draws in it
//
//  Follows Taito's schematics of October 1984 (video board W51 00036A, RAM board
//  W51 00037A). The three Fujitsu MB1551x chips that run the drawing are only boxes
//  on them, so the modes of a job are the ones found by the authors of MAME's
//  halleys.cpp (Phil Stroffolino, Acho A. Tang).
//
//  A job is 16 bytes in the shared memory at 0000-0FFF, the "slot":
//    0    start: bit 0 = 0 starts the job, bits 7-6 name a quarter of the picture
//    5    how: 7 group, 6-5 -, 4 mirror Y, 3 mirror X, 2 colour on, 1 -, 0 skip colour 0
//    6    7 ROM bank, 3-0 exchange: which ROM each of the four bit planes comes from
//    7    7 plane, 6 ROM bank, 4 the whole memory, 3-0 a 1 keeps a bit plane from being written
//    8 9  Y, X        A B  height, width-1        C-D E-F  two data addresses
//  Odd slots draw. The even slot before it erases: the board writes each odd slot it has
//  drawn into the memory chip of the even one as well.
//
//  The picture memory is two planes R and X of 256 x 256 dots with 4 bits each (32 chips
//  4116). These planes follow the schematic (W51 00036A and 00037A), and MAME does not model
//  them: it has six layers and a list of special commands instead. Lines 0-7 and 248-255 of
//  each plane, which nobody sees,
//  are a table with four bytes for each line of the picture. The board reads them in the
//  horizontal blanking. Bytes: pattern (bit 3 of the dots), place (bit 2), colour (bit 1),
//  and one more (bit 0). Each line has so
//    4 strips of 8 dots  RJH RJL XJH XJL: the stars and the nebulas
//    1 bar               colour from R, a mask of 8 columns from X: behind the status bar
//
//  The board waits with a job until the beam is in another quarter of the picture. The
//  core draws at once, and puts the picture together once per frame instead.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module blitter
(
	input             clk,
	input             reset,

	// slots, processor side
	input      [11:0] cpu_a,
	input       [7:0] cpu_d,
	input             cpu_we,       // one clk
	output      [7:0] cpu_q,
	output            full,         // the processor has to wait

	// data ROMs
	input             rom_wr,
	input      [16:0] rom_wa,       // as in the .mra, turned round here
	input       [7:0] rom_wd,

	// colours
	output      [4:0] cpal_a,
	input       [7:0] cpal_d,

	// hits
	output reg        hit,
	output reg  [7:0] hit_id,

	// picture
	input             compose,      // one clk: put the picture together
	input             compose_now,  // do not wait for open jobs any longer
	output            composing,
	input             flip,         // the display begins with the last line
	input       [7:0] scroll_yh, scroll_x, scroll_yl, scroll_r,
	input       [7:0] bg_ctrl,      // FFA0, upside down
	input       [7:0] priority_ctrl,// FFA1, upside down
	input       [7:0] show_y, show_x,
	output      [7:0] show_d,       // IIRRGGBB, one clk later

	output            busy
);

//////////////////////////// slots and the job queue ////////////////////////////

reg  [11:0] s_a;
reg         s_we;
wire  [7:0] s_q;
reg   [7:0] s_d;
tdpram #(12, 8) slots
(
	.clk(clk),
	.a_addr(cpu_a), .a_din(cpu_d), .a_we(cpu_we), .a_dout(cpu_q),
	.b_addr(s_a), .b_din(s_d), .b_we(s_we), .b_dout(s_q)
);

// Reads the job as it is at the moment of the start. Three steps per byte:
// address, wait, take (and copy).
reg   [7:0] g_slot;
reg   [4:0] g_k;
reg   [1:0] g_step = 0;
reg         g_run = 0;
reg   [7:0] g_b[5:15];
reg         g_push;
wire        g_split = (g_slot >= 8'hF4);

always @(posedge clk) begin
	g_push <= 0;
	s_we   <= 0;
	if (cpu_we && cpu_a[3:0] == 0) begin
		g_slot <= cpu_a[11:4];
		g_run  <= 1;
		g_k    <= 0;
		g_step <= 0;
	end
	else if (g_run) begin
		g_step <= g_step + 1'd1;
		case (g_step)
			// byte 16 is the group flag of the slot after an even one
			0: s_a <= g_k[4] ? {g_slot | 8'd1, 4'd5} : {g_slot, g_k[3:0]};
			2: begin
				if (g_k[4]) begin
					if (!g_slot[0] && !g_split) g_b[5][7] <= s_q[7];
				end
				else begin
					if (g_k >= 5) g_b[g_k[3:0]] <= s_q;
					if (g_slot[0] && !g_split) begin
						s_a  <= {g_slot - 8'd1, g_k[3:0]};
						s_d  <= s_q;
						s_we <= 1;
					end
				end
			end
			3: begin
				g_k <= g_k + 1'd1;
				if (g_k[4]) begin g_run <= 0; g_push <= 1; end
			end
			default:;
		endcase
	end
	if (reset) begin g_run <= 0; g_push <= 0; end
end

wire [95:0] q_in = {g_slot, g_b[5], g_b[6], g_b[7], g_b[8], g_b[9], g_b[10], g_b[11], g_b[12], g_b[13], g_b[14], g_b[15]};
wire [95:0] q_out;
reg   [6:0] q_wr = 0, q_rd = 0;
wire  [6:0] q_n = q_wr - q_rd;
sdpram #(7, 96) queue (.clk(clk), .we(g_push), .wa(q_wr), .wd(q_in), .ra(q_rd), .rd(q_out));
assign full = (q_n > 7'd120);
always @(posedge clk) begin
	if (g_push) q_wr <= q_wr + 1'd1;
	if (reset)  q_wr <= 0;
end

////////////////////////////////// data ROMs //////////////////////////////////

// The two data addresses are read in turns on the board, here at the same time.
reg  [15:0] ga, gb;
wire  [7:0] ga_lo, ga_hi, gb_lo, gb_hi;
tdpram #(16, 8) gfx_lo (.clk(clk), .a_addr(rom_wr ? ~rom_wa[15:0] : ga), .a_din(rom_wd), .a_we(rom_wr & ~rom_wa[16]), .a_dout(ga_lo),
	.b_addr(gb), .b_din(8'd0), .b_we(1'b0), .b_dout(gb_lo));
tdpram #(16, 8) gfx_hi (.clk(clk), .a_addr(rom_wr ? ~rom_wa[15:0] : ga), .a_din(rom_wd), .a_we(rom_wr &  rom_wa[16]), .a_dout(ga_hi),
	.b_addr(gb), .b_din(8'd0), .b_we(1'b0), .b_dout(gb_hi));

/////////////////////////////// picture memory ////////////////////////////////

reg  [15:0] wa;
reg   [3:0] we_r, we_x, wd;          // one bit per bit plane
reg         we_m, wd_m;
reg  [15:0] ra_r, ra_x, ra_m;
wire  [3:0] r_q, x_q;
wire        mark_q;
genvar i;
generate for (i = 0; i < 4; i = i + 1) begin : planes
	sdpram #(16, 1) r (.clk(clk), .we(we_r[i]), .wa(wa), .wd(wd[i]), .ra(ra_r), .rd(r_q[i]));
	sdpram #(16, 1) x (.clk(clk), .we(we_x[i]), .wa(wa), .wd(wd[i]), .ra(ra_x), .rd(x_q[i]));
end endgenerate
// Not on the board: which dots of R belong to an object that can be hit. The board's
// own way is inside its chips.
sdpram #(16, 1) marks (.clk(clk), .we(we_m), .wa(wa), .wd(wd_m), .ra(ra_m), .rd(mark_q));

///////////////////////////////// the drawing /////////////////////////////////

// job, unpacked
wire  [7:0] j_slot  = q_out[95:88];
wire  [7:0] j_mode  = q_out[87:80];
wire  [7:0] j_col   = q_out[79:72];
wire  [7:0] j_code  = q_out[71:64];
wire  [7:0] j_y     = q_out[63:56];
wire  [7:0] j_x     = q_out[55:48];
wire  [7:0] j_h     = q_out[47:40];
wire  [8:0] j_w     = {1'b0, q_out[39:32]} + 9'd1;
wire [15:0] j_s1    = q_out[31:16];
wire [15:0] j_s2    = q_out[15:0];
wire [15:0] j_bank  = {j_col[7], j_code[6], 14'd0};
wire        j_raw   = j_code[4];
wire        j_rev   = ~j_raw & (j_s1[15] | j_s2[15]);

localparam IDLE = 0, LOAD = 1, SETUP = 2, SETUP2 = 3, SETUP3 = 4, WALK = 5, FLUSH = 6, TABLE = 7, COMP = 8, NEXT = 9;
reg   [3:0] st = IDLE;
reg   [2:0] flush;

reg         on, keep;                // draw (or erase), leave colour 0 out
reg         plane, group, raw;
reg   [3:0] lanes, exch;
reg         marks_on, mark_new, hit_on;
reg signed [9:0] x0, x, y;
reg   [8:0] w, cx;
reg   [7:0] h, cy;
reg signed [18:0] off, off_row;
reg signed [10:0] dx, dy;            // steps in the data
reg  [15:0] base1, base2;
reg         fx, fy, rev, still1, still2, back1, back2;
reg  [16:0] area;
reg         hit_any;
reg   [7:0] slot;

// An address stands still or counts backwards, the 8 dots of a byte go on as ever.
function [15:0] place(input [15:0] base, input [15:0] o, input still, input back);
	place = still ? base : back ? base - o : base + o;
endfunction
always @(*) begin
	ga = place(base1, off[18:3], still1, back1);
	gb = place(base2, off[18:3], still2, back2);
end

// pipe: a address, b data
reg         b_v;
reg   [2:0] b_p;
reg  [15:0] b_xy;
wire        a_lo = ga_lo[b_p], a_hi = ga_hi[b_p], b_lo = gb_lo[b_p], b_hi = gb_hi[b_p];
wire  [3:0] pix  = {exch[1] ? b_lo : b_hi, exch[0] ? a_lo : a_hi, exch[3] ? b_hi : b_lo, exch[2] ? a_hi : a_lo};
wire        some = a_lo | a_hi | b_lo | b_hi;
wire        in_x = raw | (x >= 0 && x <= 255);
wire        in_y = raw | (y >= 8 && y <= 247);
wire        last_x = (cx == w - 1'd1);
wire        last_y = (cy == h - 1'd1);

// picture
reg         c_wait = 0, c_any = 0;
reg   [6:0] c_mark;                  // jobs from before the call
reg   [7:0] c_x, c_y, c_n;
reg   [4:0] c_t;
reg   [3:0] c_v = 0;
reg   [1:0] t_v = 0;
reg   [3:0] t_n, t_n2;
reg  [15:0] c_a1, c_a2, c_a3;
reg   [7:0] yh, xx, yl, xr, bg, pr;  // as they were at the start of the picture
wire  [7:0] c_th = c_y - yh, c_tl = c_y - yl;
wire  [7:0] c_tt = c_t[3] ? c_th : c_tl;
assign composing = (st == TABLE) | (st == COMP) | (st == NEXT) | (|c_v);

assign busy = (st != IDLE) | g_run | g_push | (q_n != 0) | c_wait;

always @(*) begin
	ra_m = {y[7:0], x[7:0]};
	ra_r = (st == TABLE) ? {{5{c_t[3]}}, c_tt, c_t[2:0]} : {c_y, c_x};
	ra_x = ra_r;
end

always @(posedge clk) begin
	we_r <= 0;
	we_x <= 0;
	we_m <= 0;
	hit  <= 0;
	b_v  <= 0;
	if (compose) begin c_wait <= 1; c_mark <= q_wr + (g_run | g_push); end

	case (st)
	IDLE: begin
		if (c_wait && (q_rd == c_mark || compose_now)) begin
			c_wait <= 0;
			c_x    <= 0;
			c_n    <= 0;
			c_t    <= 0;
			c_y    <= flip ? 8'd247 : 8'd8;
			{yh, xx, yl, xr, bg, pr} <= {scroll_yh, scroll_x, scroll_yl, scroll_r, bg_ctrl, priority_ctrl};
			st     <= TABLE;
		end
		else if (q_n != 0) st <= LOAD;
	end

	LOAD: st <= SETUP;                // the queue's memory answers

	SETUP: begin
		q_rd   <= q_rd + 1'd1;
		slot   <= j_slot;
		on     <= j_mode[2];
		keep   <= j_mode[0];
		plane  <= j_code[7];
		raw    <= j_raw;
		lanes  <= ~j_code[3:0];
		exch   <= j_col[3:0];
		// The group of an even slot is the one of the odd slot after it. The
		// engine flame counts as group 0, which makes hits on it more exact.
		group  <= j_mode[7] && (j_slot != 8'h1A) && (j_slot != 8'h1B);
		marks_on <= ~j_code[7] & ~(j_raw & (j_code[3:0] != 0));
		mark_new <= (j_s1[13:0] == j_s2[13:0]) ? j_code[3] : (j_mode[7] && (j_slot != 8'h1A) && (j_slot != 8'h1B)) || (j_col[3:0] != 0);
		hit_on   <= ~j_code[7] & ~j_raw & j_mode[2] & j_mode[0] & ~(j_mode[7] && (j_slot != 8'h1A) && (j_slot != 8'h1B)) && j_col[3:0] == 0 && j_s1[13:0] != j_s2[13:0];
		hit_any <= 0;
		w      <= j_w;
		h      <= j_h;
		cx     <= 0;
		cy     <= 0;
		y      <= (~j_raw & j_mode[4]) ? {2'b00, j_y} - {2'b00, j_h} + 10'd1 : {2'b00, j_y};
		x      <= (~j_raw & j_mode[3]) ? {2'b00, j_x} - {1'b0, j_w} + 10'd1 : {2'b00, j_x};
		x0     <= (~j_raw & j_mode[3]) ? {2'b00, j_x} - {1'b0, j_w} + 10'd1 : {2'b00, j_x};
		base1  <= j_bank + {2'b00, j_s1[13:0]};
		base2  <= j_bank + {2'b00, j_s2[13:0]};
		rev    <= j_rev;
		still1 <= j_raw ? j_s1[14] : (j_s1[14] | j_s2[14]);
		still2 <= j_raw ? j_s2[14] : (j_s1[14] | j_s2[14]);
		back1  <= j_raw & j_s1[15];
		back2  <= j_raw & j_s2[15];
		fx     <= (~j_raw & j_mode[3]) ^ j_rev;
		fy     <= (~j_raw & j_mode[4]) ^ j_rev;
		area   <= j_w * j_h;
		st     <= (j_h == 0) ? IDLE : SETUP2;
	end

	// where in the data an object starts
	SETUP2: begin
		off <= (rev ? 19'sd8 - $signed({2'b00, area}) : 19'sd0) + (fy ? $signed({2'b00, area}) - $signed({10'd0, w}) : 19'sd0);
		dx  <= fx ? -11'sd1 : 11'sd1;
		dy  <= fy ? -$signed({2'b00, w}) : $signed({2'b00, w});
		st  <= SETUP3;
	end
	SETUP3: begin
		if (fx) begin off <= off + $signed({10'd0, w}) - 19'sd1; off_row <= off + $signed({10'd0, w}) - 19'sd1; end
		else off_row <= off;
		st <= WALK;
	end

	// one dot per clock
	WALK: begin
		b_v  <= in_x & in_y;
		b_xy <= {y[7:0], x[7:0]};
		b_p  <= off[2:0];
		cx   <= cx + 1'd1;
		x    <= x + 10'd1;
		off  <= off + dx;
		if (last_x) begin
			cx      <= 0;
			x       <= x0;
			cy      <= cy + 1'd1;
			y       <= y + 10'd1;
			off_row <= off_row + dy;
			off     <= off_row + dy;
			if (last_y) begin st <= FLUSH; flush <= 3; end
		end
	end

	FLUSH: begin
		flush <= flush - 1'd1;
		if (flush == 1) begin
			st <= IDLE;
			if (hit_any) begin hit <= 1; hit_id <= slot; end
			hit_any <= 0;
		end
	end

	// The table of this line, 2 x 8 dots
	TABLE: begin
		c_t <= c_t + 1'd1;
		if (c_t == 5'd17) begin c_t <= 0; st <= COMP; end
	end

	COMP: begin
		c_x <= c_x + 1'd1;
		if (&c_x) begin st <= NEXT; flush <= 5; end
	end

	NEXT: begin
		flush <= flush - 1'd1;
		if (flush == 1) begin
			c_y <= flip ? c_y - 1'd1 : c_y + 1'd1;
			c_n <= c_n + 1'd1;
			st  <= (c_n == 8'd239) ? IDLE : TABLE;
		end
	end
	default: st <= IDLE;
	endcase

	// second half of the pipe: what is written
	if (b_v) begin
		wa   <= b_xy;
		wd   <= on ? pix : 4'd0;
		wd_m <= on && some && mark_new;
		if (!keep || some) begin
			if (plane) we_x <= lanes; else we_r <= lanes;
			// a group 0 object leaves the mark of a group 1 object behind it
			we_m <= marks_on && (on || !keep || group);
		end
		if (hit_on && some && mark_q) hit_any <= 1;
	end

	if (reset) begin
		st     <= IDLE;
		q_rd   <= 0;
		c_wait <= 0;
		// clear the memory, takes 65536 clocks
		wa   <= wa + 1'd1;
		wd   <= 0;
		wd_m <= 0;
		we_r <= '1;
		we_x <= '1;
		we_m <= 1;
	end
end

/////////////////////////////////// picture ///////////////////////////////////

// The table bytes, in the order of the schematic's priority circuit: 3 RJH, 2 RJL, 1 XJH, 0 XJL
reg [7:0] pattern[0:3], at[0:3], colour[0:3];
reg [7:0] bar_colour, bar_mask;
always @(posedge clk) begin
	t_v  <= {t_v[0], (st == TABLE) && !c_t[4]};
	t_n  <= c_t[3:0];
	if (t_v[0]) begin
		{pattern[{1'b1, t_n[3]}][t_n[2:0]], at[{1'b1, t_n[3]}][t_n[2:0]], colour[{1'b1, t_n[3]}][t_n[2:0]]} <= r_q[3:1];
		{pattern[{1'b0, t_n[3]}][t_n[2:0]], at[{1'b0, t_n[3]}][t_n[2:0]], colour[{1'b0, t_n[3]}][t_n[2:0]]} <= x_q[3:1];
		if (t_n[3]) begin bar_colour[t_n[2:0]] <= r_q[0]; bar_mask[t_n[2:0]] <= x_q[0]; end
	end
end

// Step 1 the memory answers and the strips are compared, 2 priority, 3 colour, 4 write
function strip(input [7:0] p, input [7:0] d);
	strip = (d[7:3] == 0) && p[d[2:0]];
endfunction
reg [7:0] c_x1;
reg [3:0] s_on;
reg [3:0] o_r, o_x;
reg       s_bar, s_half;
always @(posedge clk) begin
	c_v  <= {c_v[2:0], st == COMP};
	c_x1 <= c_x;
	c_a1 <= {c_y, c_x};
	c_a2 <= c_a1;
	c_a3 <= c_a2;
	o_r  <= r_q;
	o_x  <= x_q;
	s_on <= {strip(pattern[3], c_x1 - xr - at[3]), strip(pattern[2], c_x1 - xr - at[2]),
	         strip(pattern[1], c_x1 - xx - at[1]), strip(pattern[0], c_x1 - xx - at[0])};
	// bit 0 clears the bar's mask, bit 7 shuts it off; bit 2: the right half shows colour 0 of R
	s_bar  <= bg[0] && !bg[7] && bar_mask[c_x1[7:5]];
	s_half <= bg[2] && c_x1[7];
end

// The order of the layers follows the schematic's two priority encoders (IC82, IC93), which
// MAME does not model. The second one has the normal order. What the register FFA1 puts in the first one comes before it: on the board a 0 in the (upside down)
// register does that. So the comet's wall and the score, colours 8-15 of X, hide the
// parts of the ship with colours 0-7 of R, as films of two real cabinets show.
wire [7:0] first  = ~pr & {o_r[3], o_x[3], o_r != 0, s_on, s_bar};
wire [7:0] second = {o_r != 0, o_x != 0, s_half, s_on, s_bar};
wire [7:0] which  = (first != 0) ? first : second;
reg  [4:0] c_pal;
reg        c_direct;
reg  [7:0] c_byte;
always @(posedge clk) begin
	c_direct <= 0;
	c_byte   <= bar_colour;
	c_pal    <= {1'b1, o_x};
	casez (which)
		8'b1???????: c_pal <= {1'b0, o_r};
		8'b01??????: ;
		8'b001?????: c_pal <= {1'b0, o_r};
		8'b0001????: begin c_direct <= 1; c_byte <= colour[3]; end
		8'b00001???: begin c_direct <= 1; c_byte <= colour[2]; end
		8'b000001??: begin c_direct <= 1; c_byte <= colour[1]; end
		8'b0000001?: begin c_direct <= 1; c_byte <= colour[0]; end
		8'b00000001: c_direct <= 1;
		default: ;                   // nothing: colour 0 of X
	endcase
end
assign cpal_a = c_pal;

localparam [15:0] TOP = 16'h0800;    // 240 lines are seen
localparam        SEEN = 240 * 256;
sdpram #(16, 8, SEEN, 1024) picture
(
	.clk(clk),
	.we(c_v[2]), .wa(c_a3 - TOP), .wd(c_direct ? c_byte : cpal_d),
	.ra({show_y, show_x} - TOP), .rd(show_d)
);

endmodule
