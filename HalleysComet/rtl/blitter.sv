//============================================================================
//  Taito Halley's Comet board: picture memory and the circuit that draws in it
//
//  The board does this with three Fujitsu MB1551x chips. Nobody has published
//  how they work inside. The drawing rules here are the ones found by the
//  authors of MAME's halleys.cpp (Phil Stroffolino, Acho A. Tang).
//
//  A job is 16 bytes in the shared memory at 0000-0FFF, the "slot":
//    0    start: writing here starts the job
//    5    how: 7 group, 6-5 -, 4 mirror Y, 3 mirror X, 2 colour on, 1 -, 0 skip colour 0
//    6    7 bank, 3-0 colour of one colour jobs or command options
//    7    7 plane, 6 bank, 4 background, 3-0 command
//    8 9  Y, X        A B  height, width-1        C-D E-F  two data addresses
//  Odd slots draw. The even slot before it erases, so the board copies each
//  odd slot it has drawn to the even one.
//
//  Layers, front to back:
//    0 1  objects         {kind, value}: kind 0 colour 0-31, 1 the same but
//                         behind everything, 2 the same and "can be hit", 3 IIRRGGBB
//    2    background      {used, IIRRGGBB}, scrolls
//    4 5  stars           {used, grey},     scroll
//
//  Once per frame all layers are put together in a picture that the display
//  reads. The game erases and draws all the time, so this keeps half drawn
//  objects off the screen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Parts of the ship disappear in front of the comet's wall, as in recordings on film of two
// real cabinets; this differs from MAME.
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

	// colours for the jobs that write IIRRGGBB, and for the picture
	output      [4:0] pal_a,
	input       [7:0] pal_d,
	output      [4:0] cpal_a,
	input       [7:0] cpal_d,
	output      [4:0] upal_a,       // the same, for what is behind a see-through object
	input       [7:0] upal_d,
	input             see_through,

	// hits
	output reg        hit,
	output reg  [7:0] hit_id,

	// picture
	input             compose,      // one clk: put the picture together
	input             compose_now,  // do not wait for open jobs any longer
	output            composing,
	input       [7:0] scroll_y0, scroll_x0, scroll_y1, scroll_x1,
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

// Bits 0 and 2 of a pixel come from the first address, 1 and 3 from the second.
reg  [15:0] ga, gb;
wire  [7:0] ga_lo, ga_hi, gb_lo, gb_hi;
tdpram #(16, 8) gfx_lo (.clk(clk), .a_addr(rom_wr ? ~rom_wa[15:0] : ga), .a_din(rom_wd), .a_we(rom_wr & ~rom_wa[16]), .a_dout(ga_lo),
	.b_addr(gb), .b_din(8'd0), .b_we(1'b0), .b_dout(gb_lo));
tdpram #(16, 8) gfx_hi (.clk(clk), .a_addr(rom_wr ? ~rom_wa[15:0] : ga), .a_din(rom_wd), .a_we(rom_wr &  rom_wa[16]), .a_dout(ga_hi),
	.b_addr(gb), .b_din(8'd0), .b_we(1'b0), .b_dout(gb_hi));

/////////////////////////////////// layers ////////////////////////////////////

reg  [15:0] wa;
reg   [5:0] we;                      // one bit per layer, 3 is never shown
reg   [9:0] wd;
reg  [15:0] ra01, ra2, ra4, ra5;
wire  [9:0] l0_q, l1_q;
wire  [8:0] l2_q;
wire  [4:0] l4_q, l5_q;
// The first two do not scroll, so only their 240 visible lines are kept
localparam [15:0] TOP = 16'h0800;
localparam        SEEN = 240 * 256;
sdpram #(16, 10, SEEN, 1024) layer0 (.clk(clk), .we(we[0]), .wa(wa - TOP), .wd(wd), .ra(ra01 - TOP), .rd(l0_q));
sdpram #(16, 10, SEEN, 1024) layer1 (.clk(clk), .we(we[1]), .wa(wa - TOP), .wd(wd), .ra(ra01 - TOP), .rd(l1_q));
sdpram #(16,  9, 65536, 1024) layer2 (.clk(clk), .we(we[2]), .wa(wa), .wd({wd[8], wd[7:0]}),   .ra(ra2),  .rd(l2_q));
sdpram #(16,  5, 65536, 2048) layer4 (.clk(clk), .we(we[4]), .wa(wa), .wd({wd[8], wd[7:4]}),   .ra(ra4),  .rd(l4_q));
sdpram #(16,  5, 65536, 2048) layer5 (.clk(clk), .we(we[5]), .wa(wa), .wd({wd[8], wd[7:4]}),   .ra(ra5),  .rd(l5_q));

reg         stars_on = 0;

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
wire  [3:0] j_cmd   = j_code[3:0];
wire [15:0] j_bank  = {j_col[7], j_code[6], 14'd0};
wire        j_std   = ~j_code[4] & (j_cmd[2:0] == 0);
wire        j_skip0 = j_mode[0];
wire        j_colon = j_mode[2];
wire        j_low   = (j_y >= 8'hF8);

localparam IDLE = 0, LOAD = 1, SETUP = 2, SETUP2 = 3, SETUP3 = 4, WALK = 5, BAR = 6, BAR1 = 7, BAR2 = 8, BARROW = 9,
	STAR = 10, STAR1 = 11, STAR2 = 12, STARW = 13, TILE = 14, TILE1 = 15, TILE2 = 16, TILEW = 17, FLUSH = 18, COMP = 19, XOR1 = 20, XOR2 = 21;
reg   [4:0] st = IDLE;
reg   [2:0] flush;

// what the walk does with each pixel
localparam M_WIPE = 0, M_MULTI = 1, M_RGB = 2, M_PEN = 3, M_ERASE = 4, M_FILL = 5, M_XOR = 6;
reg   [2:0] mode;
reg         keep;                    // skip colour 0
reg   [5:0] dst;                     // layers written
reg         layer;                   // object layer
reg         group;
reg   [9:0] pen;
reg   [7:0] fill;
reg         wrap;                    // commands wrap round the screen, objects are cut
reg signed [9:0] x0, y0, x, y;
reg   [8:0] w, cx;
reg   [8:0] h, cy;
reg signed [18:0] off, off_row;
reg signed [10:0] dx, dy;            // steps in the data
reg  [18:0] base1, base2;
reg         fx, fy, rev, still;
reg  [16:0] area;
reg         hit_any;
reg   [7:0] slot;

// bars, stars, tiles
reg  [15:0] p1, p2;
reg         h1, h2;                  // which half of the ROM
reg         bar_back, bar_still, bar_two;
reg   [8:0] bar_left;
reg   [7:0] cell_bits, cell_pos;
reg   [3:0] n;
reg   [8:0] sx, sy;
reg   [7:0] bits, bcol;
reg  [15:0] ta;

// colour of a one colour object: 3 7 b f 2 6 a e 1 5 9 d 0 4 8 c
function [3:0] penx(input [3:0] c);
	penx = {c[1:0], ~c[3:2]};
endfunction

function [4:0] tyre(input [2:0] v);
	case (v) 0: tyre = 0; 1: tyre = 5; 2: tyre = 9; 3: tyre = 13; 4: tyre = 16; 5: tyre = 20; 6: tyre = 24; default: tyre = 28; endcase
endfunction

// pipe: a address, b data
wire [18:0] pa1 = base1 + off;
wire [18:0] pa2 = base2 + off;
reg         b_v;
reg   [2:0] b_p1, b_p2;
reg  [15:0] b_xy;
wire  [3:0] pix  = {gb_hi[b_p2], ga_hi[b_p1], gb_lo[b_p2], ga_lo[b_p1]};
wire        pix1 = ga_hi[b_p1] | ga_lo[b_p1];
wire  [9:0] old  = layer ? l1_q : l0_q;
wire  [4:0] star = dst[5] ? l5_q : l4_q;
wire        in_x = wrap | (x >= 0 && x <= 255);
wire        in_y = wrap | (y >= 8 && y <= 247);
wire        last_x = (cx == w - 1'd1);
wire        last_y = (cy == h - 1'd1);

assign pal_a = {pen[4], pix};        // M_RGB: the pen holds the plane bit

// picture
reg         c_run = 0, c_wait = 0;
reg   [7:0] c_x, c_y;
reg   [3:0] c_v = 0;
reg  [15:0] c_a1, c_a2, c_a3;
reg   [8:0] c_bg;                    // {is a colour number, value}
reg   [9:0] c_l0;
reg   [8:0] c_pix;
reg   [4:0] c_under;
reg         c_through = 0;
reg   [7:0] sy0, sx0, sy1, sx1;      // the scroll places at the start of the picture
wire  [7:0] y5 = c_y - sy0, x5 = c_x - sx0;
wire  [7:0] y4 = c_y - sy1, x4 = c_x - sx1;
assign composing = (st == COMP) | (|c_v);

assign busy = (st != IDLE) | g_run | g_push | (q_n != 0) | c_wait;

always @(*) begin
	ra01 = {y[7:0], x[7:0]};
	ra2  = 0;
	ra4  = {y[7:0], x[7:0]};
	ra5  = {y[7:0], x[7:0]};
	if (st == COMP) begin
		ra01 = {c_y, c_x};
		ra2  = {y4, x4};
		ra4  = {y4, x4};
		ra5  = {y5, x5};
	end
	ga = (st == WALK) ? pa1[18:3] : p1;
	gb = (st == WALK) ? pa2[18:3] : p2;
end

always @(posedge clk) begin
	we  <= 0;
	hit <= 0;
	b_v <= 0;
	if (compose) c_wait <= 1;

	case (st)
	IDLE: begin
		if (c_wait && ((!g_run && !g_push && q_n == 0) || compose_now)) begin
			c_wait <= 0;
			c_x    <= 0;
			c_y    <= 8'd8;
			{sy0, sx0, sy1, sx1} <= {scroll_y0, scroll_x0, scroll_y1, scroll_x1};
			st     <= COMP;
		end
		else if (q_n != 0) st <= LOAD;
	end

	LOAD: st <= SETUP;                // the queue's memory answers

	SETUP: begin
		q_rd   <= q_rd + 1'd1;
		slot   <= j_slot;
		keep   <= j_skip0;
		layer  <= j_code[7];
		dst    <= 0;
		wrap   <= 1;
		hit_any <= 0;
		w      <= j_w;
		h      <= {1'b0, j_h};
		cx     <= 0;
		cy     <= 0;
		x      <= {2'b00, j_x};
		y      <= {2'b00, j_y};
		x0     <= {2'b00, j_x};
		off    <= 0;
		dx     <= 0;
		dy     <= 0;
		p1     <= j_bank + {2'b00, j_s1[13:0]};
		p2     <= j_bank + {2'b00, j_s2[13:0]};
		base1  <= {j_bank + {2'b00, j_s1[13:0]}, 3'd0};
		base2  <= {j_bank + {2'b00, j_s2[13:0]}, 3'd0};
		// The group of an even slot is the one of the odd slot after it. The
		// engine flame counts as group 0, which makes hits on it more exact.
		group  <= j_mode[7] && (j_slot != 8'h1A) && (j_slot != 8'h1B);
		rev    <= j_s1[15] | j_s2[15];
		still  <= j_s1[14] | j_s2[14];
		fx     <= j_mode[3] ^ (j_s1[15] | j_s2[15]);
		fy     <= j_mode[4] ^ (j_s1[15] | j_s2[15]);
		area   <= j_w * j_h;
		pen    <= {1'b0, j_cmd[3], 3'd0, j_code[7], 4'd0};
		fill   <= 0;
		mode   <= M_WIPE;
		n      <= 0;
		bar_back  <= j_s1[15];
		bar_still <= j_s1[14];
		bar_two   <= ~j_s2[14];
		h1     <= 0;
		h2     <= 0;

		if (j_h == 0) st <= IDLE;
		else if (j_std) begin
			wrap <= 0;
			dst[j_code[7]] <= 1;
			if (j_mode[3]) begin x0 <= {2'b00, j_x} - {1'b0, j_w} + 10'd1; x <= {2'b00, j_x} - {1'b0, j_w} + 10'd1; end
			if (j_mode[4]) y <= {2'b00, j_y} - {2'b00, j_h} + 10'd1;
			if (!j_colon) mode <= j_skip0 ? M_ERASE : M_WIPE;
			else if (j_s1[13:0] == j_s2[13:0]) begin
				mode <= M_PEN;
				if (penx(j_col[3:0]) == 0) pen <= 0;
				else pen[3:0] <= penx(j_col[3:0]);
			end
			else if (j_col[3:0] != 0) begin
				mode <= M_RGB;
				fill <= (j_col[3:0] == 4'd10) ? 8'hFC : 8'hFF;
			end
			else mode <= M_MULTI;
			st <= SETUP2;
		end
		else if (j_cmd != 0 && (j_h > 8 || (j_y >= 8 && !j_low))) st <= IDLE;
		else begin
			// commands count in strips of 32 lines
			if (j_cmd != 0 && j_cmd != 5) begin
				h <= {j_h[3:0], 5'd0};
				y <= {2'b00, j_y[2:0], 5'd0};
			end
			if (!j_skip0 && !j_colon) begin
				st <= WALK;
				if (j_cmd == 0) begin
					if (j_y == 8'hFF && j_h == 1) begin
						dst[j_code[7] ? 5 : 4] <= 1;
						h        <= 9'd256;
						y        <= 0;
						stars_on <= ~j_code[7];
					end
					else begin
						dst[{j_code[4], j_code[7]}] <= 1;
						dst[{1'b0, j_code[7]}]      <= 1;
					end
				end
				else if (j_cmd == 3 || j_cmd == 13) dst[j_code[7] ? 5 : 4] <= 1;
				else dst[{j_code[4], j_code[7]}] <= 1;
			end
			else if (!j_colon) st <= IDLE;
			else case (j_cmd)
				3: begin
					dst[j_code[7] ? 5 : 4] <= 1;
					stars_on <= j_code[7];
					sx <= 0;
					sy <= 0;
					p1 <= j_bank + {2'b00, j_s2[13:0]};
					p2 <= j_bank + {2'b00, j_s2[13:0]} - 16'h100;
					st <= STAR;
				end
				13: begin
					dst[j_code[7] ? 5 : 4] <= 1;
					mode <= M_XOR;
					st   <= XOR1;
				end
				14: begin
					dst[{j_code[4], 1'b0}] <= 1;
					mode <= M_FILL;
					h2   <= ~j_s2[14];
					h1   <= j_s2[14] & j_col[2];
					if (j_s2[14]) bar_left <= (j_x < 32) ? 9'd1 : 9'd0;
					else begin
						bar_left <= (j_w + 9'd31) >> 5;
						w        <= 9'd32;
					end
					st <= j_code[7] ? IDLE : BAR;
				end
				5: begin
					dst[2] <= 1;
					ta <= {tyre(j_y[2:0]), 11'd0} + (j_low ? 16'h0800 : 16'd0) + {8'd0, j_x} - (j_y[0] ? 16'd8 : 16'd0);
					st <= j_code[7] ? IDLE : TILE;
				end
				default: st <= IDLE;
			endcase
		end
	end

	// where in the data an object starts
	SETUP2: begin
		off <= (rev ? 19'sd8 - $signed({2'b00, area}) : 19'sd0) + (fy ? $signed({2'b00, area}) - $signed({10'd0, w}) : 19'sd0);
		dx  <= still ? 11'sd0 : fx ? -11'sd1 : 11'sd1;
		dy  <= still ? 11'sd0 : fy ? -$signed({2'b00, w}) : $signed({2'b00, w});
		st  <= SETUP3;
	end
	SETUP3: begin
		if (fx) begin off <= off + $signed({10'd0, w}) - 19'sd1; off_row <= off + $signed({10'd0, w}) - 19'sd1; end
		else off_row <= off;
		st <= WALK;
	end

	// one pixel per clock
	WALK: begin
		b_v  <= in_x & in_y;
		b_xy <= {y[7:0], x[7:0]};
		b_p1 <= pa1[2:0];
		b_p2 <= pa2[2:0];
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

	// star colours: the byte to mix in
	XOR1: st <= XOR2;
	XOR2: begin fill <= ~gb_lo; st <= WALK; end

	// bars: one byte per line, two columns in turns
	BAR:  st <= (bar_left == 0) ? IDLE : BAR1;
	BAR1: begin cx <= 0; x <= x0; st <= BAR2; end
	BAR2: begin
		fill <= h1 ? ga_hi : ga_lo;
		if (!bar_still) p1 <= bar_back ? p1 - 1'd1 : p1 + 1'd1;
		st <= BARROW;
	end
	BARROW: begin
		b_v  <= (fill != 0);
		b_xy <= {y[7:0], x[7:0]};
		x    <= x + 10'd1;
		cx   <= cx + 1'd1;
		if (last_x) begin
			cy <= cy + 1'd1;
			y  <= y + 10'd1;
			st <= BAR1;
			if (last_y) begin
				cy <= 0;
				y  <= {2'b00, y[7:0] - h[7:0] + 8'd1};
				x0 <= x0 + 10'd32;
				p1 <= p2; p2 <= p1;
				h1 <= h2; h2 <= h1;
				bar_left <= bar_left - 1'd1;
				st <= BAR;
			end
		end
	end

	// stars: 16 x 16 cells with up to 8 stars, whose places and grey come from one byte
	STAR:  st <= STAR1;
	STAR1: st <= STAR2;
	STAR2: begin
		cell_bits <= ga_hi;
		cell_pos  <= gb_hi;
		bcol      <= gb_hi;
		n         <= 0;
		p1        <= p1 + 1'd1;
		p2        <= p2 + 1'd1;
		st        <= STARW;
	end
	STARW: begin
		if (cell_bits[0]) begin
			we <= dst;
			wd <= {2'b01, bcol};
			wa <= {y[7:0] + sy[7:0] + {4'd0, cell_pos[7:4]}, x0[7:0] + sx[7:0] + {4'd0, cell_pos[3:0]}};
		end
		cell_bits <= cell_bits >> 1;
		cell_pos  <= {cell_pos[0], cell_pos[7:1]};
		n         <= n + 1'd1;
		if (n == 7) begin
			st <= STAR;
			sx <= sx + 9'd16;
			if (sx + 9'd16 >= w) begin
				sx <= 0;
				sy <= sy + 9'd16;
				if (sy + 9'd16 >= h) st <= IDLE;
			end
		end
	end

	// 8 x 8 background tile: a colour and 8 pixels for each line
	TILE:  st <= TILE1;
	TILE1: st <= TILE2;
	TILE2: begin
		bcol <= ga_lo;
		bits <= ga_hi;
		p1   <= p1 + 1'd1;
		n    <= 0;
		st   <= TILEW;
	end
	TILEW: begin
		we   <= (bits[0] | keep) ? dst : 6'd0;
		wd   <= bits[0] ? {2'b01, bcol} : 10'd0;
		wa   <= ta + {12'd0, n};
		bits <= bits >> 1;
		n    <= n + 1'd1;
		if (n == 7) begin
			ta <= ta + 16'd256;
			cy <= cy + 1'd1;
			st <= (cy == 7) ? IDLE : TILE;
		end
	end

	COMP: begin
		c_x <= c_x + 1'd1;
		if (&c_x) begin
			c_y <= c_y + 1'd1;
			if (c_y == 8'd247) st <= FLUSH;
			flush <= 5;
		end
	end
	default: st <= IDLE;
	endcase

	// second half of the pipe: what is written
	if (b_v) begin
		wa <= b_xy;
		case (mode)
			M_WIPE:  begin we <= dst; wd <= 0; end
			M_MULTI: begin
				if (pix != 0) begin
					we <= dst;
					if (layer)      wd <= {1'b0, pen[8], 3'd0, pen[4], pix};
					else if (group) wd <= {2'd2, 4'd0, pix};
					else begin
						wd <= {2'd0, 4'd0, pix};
						if (keep && old[9:8] != 0) hit_any <= 1;
					end
				end
				else if (!keep) begin we <= dst; wd <= 0; end
			end
			M_RGB: begin
				if (pix != 0) begin we <= dst; wd <= {2'd3, pal_d & fill}; end
				else if (!keep) begin we <= dst; wd <= 0; end
			end
			M_PEN: begin
				if (pix1) begin we <= dst; wd <= pen; end
				else if (!keep) begin we <= dst; wd <= 0; end
			end
			M_ERASE: if (pix != 0) begin
				we <= dst;
				// a group 0 object leaves the mark of a group 1 object behind it
				wd <= (layer || group) ? 10'd0 : {(old[9:8] == 2'd3) ? 2'd1 : old[9:8], 8'd0};
			end
			M_FILL: begin we <= dst; wd <= {2'd3, fill}; end
			M_XOR:  begin we <= star[4] ? dst : 6'd0; wd <= {2'b01, {star[3:0], 4'd0} ^ fill}; end
			default:;
		endcase
	end

	if (reset) begin
		st     <= IDLE;
		q_rd   <= 0;
		c_wait <= 0;
		stars_on <= 0;
		// clear all layers, takes 65536 clocks
		wa <= wa + 1'd1;
		wd <= 0;
		we <= '1;
	end
end

/////////////////////////////////// picture ///////////////////////////////////

// Step 1 the layers answer, 2 stars and background, 3 objects, 4 colour, 5 write
reg [9:0] c_o1, c_o0;
always @(posedge clk) begin
	c_v  <= {c_v[2:0], st == COMP};
	c_a1 <= {c_y, c_x};
	c_a2 <= c_a1;
	c_a3 <= c_a2;

	// 100 is colour 0: stars are on, but there is nothing in this place
	c_bg <= l2_q[8] ? {1'b0, l2_q[7:0]} :
	        !stars_on ? 9'h000 :
	        l4_q[4] ? {1'b0, l4_q[1:0], l4_q[3:2], l4_q[3:2], l4_q[3:2]} :
	        l5_q[4] ? {1'b0, l5_q[1:0], l5_q[3:2], l5_q[3:2], l5_q[3:2]} :
	        9'h100;
	c_o1 <= l1_q;
	c_o0 <= l0_q;
end

// Kind 1 (and 3) objects of layer 1 only show where nothing is behind them.
wire       o1_used = (c_o1 != 0) && (!c_o1[8] || c_bg[8]);
wire [8:0] below   = o1_used ? {c_o1[9:8] != 3, c_o1[7:0]} : c_bg;
always @(posedge clk) begin
	c_pix     <= (c_o0 != 0) ? {c_o0[9:8] != 3, c_o0[7:0]} : below;
	c_under   <= c_o1[4:0];
	c_through <= see_through && (c_o0 != 0) && o1_used && (c_o1[9:8] != 3) && (c_o1[4:3] == 2'b11);
end

assign cpal_a = c_pix[4:0];
assign upal_a = c_under;
// Films of two real cabinets show the light grey parts of the ship vanish in front of the
// comet's wall, while its green, orange and dark parts stay, and MAME's bug list tells of
// the score shining through. The wall and the score have the colours 24-31 of their plane.
// How the board does it is not known. This rule (light in all three guns lets the back
// through) gives what the films show.
wire [7:0] c_colour = c_pix[8] ? cpal_d : c_pix[7:0];
sdpram #(16, 8, SEEN, 1024) picture
(
	.clk(clk),
	.we(c_v[2]), .wa(c_a3 - TOP), .wd((c_through && c_colour[5] && c_colour[3] && c_colour[1]) ? upal_d : c_colour),
	.ra({show_y, show_x} - TOP), .rd(show_d)
);

endmodule
