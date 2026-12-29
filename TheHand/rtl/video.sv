// Picture: 384 x 264 dots at 6 MHz, 288 x 224 visible. 15.625 kHz, 59.19 Hz.
// The scrolling field, two columns of status text on each side, six sprites.
//
// x and y below are positions in the picture as the game sees it. The board
// scans that picture from its far corner, so x = 287 - dot and y = 255 - line.
module video
(
	input             clk,
	input       [2:0] phase,      // dot clock divider, 7 = last clock of a dot

	input       [8:0] scroll,
	input             flip,       // the game's own flip, for the cocktail table
	input             osd_flip,   // added: turns the whole picture
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,    // added: 1, 2: the picture in 15/16, 7/8 of the time

	output reg [10:0] v_addr,
	input       [7:0] v_code, v_col,
	output      [9:0] s_addr,
	input       [7:0] s_data,

	output reg [11:0] chr_addr,
	input       [7:0] chr_q,
	output     [11:0] spr_addr,
	input       [7:0] spr_q,

	input             pal_wr, lut_wr,
	input       [5:0] prom_addr,
	input       [7:0] prom_data,

	output            vb_raw,
	output            ce_pix,     // the picture and sync outputs change with it
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync
);

wire ce = (phase == 7);

////////////////   COUNTERS   ////////////////

reg [8:0] h = 128, v = 248;
`ifdef SIM_MAME                          // MAME's 51200 CPU clocks a frame, to compare both step by step
reg [7:0] extra = 0;
always @(posedge clk) if (ce) begin
	if (h == 300 && v == 246 && extra != 255) extra <= extra + 1'd1;
	else begin
		h <= h + 1'd1;
		if (h == 511) h <= 128;
		if (h == 175) v <= (v == 511) ? 9'd246 : v + 1'd1;
		if (v == 247) extra <= 0;
	end
end
`else
always @(posedge clk) if (ce) begin
	h <= h + 1'd1;
	if (h == 511) h <= 128;
	if (h == 175) v <= (v == 511) ? 9'd248 : v + 1'd1;
end
`endif

// v is 248..511; its low byte is the line: 248..255 (sync), then 0..255
wire [7:0] line = v[7:0];
wire       hb   = (h >= 144) && (h < 240);
wire       vb   = ~v[8] | (line < 16) | (line >= 240);
assign     vb_raw = vb;

// Position of the sync pulses and length of the picture, set by the user. New
// values are taken over behind the third line below the picture. No pulse can be
// there and no dot, so none is cut.
reg  [3:0] ha = 0, va = 0;
reg  [1:0] mode = 0;
always @(posedge clk) if (ce && h == 152 && v == 498) begin
	{ha, va} <= {h_adj, v_adj};
	mode     <= (shorter == 3) ? 2'd2 : shorter;
end

wire [8:0] h_s = h + {{5{ha[3]}}, ha};
wire [8:0] v_n = (v < 256) ? v - 9'd248 : {1'b0, line} + 9'd8;         // 0..263, sync at 0..7
wire [8:0] v_t = v_n + {{5{va[3]}}, va} - (mode != 0);                // the shorter picture comes a line later
wire [8:0] v_s = (v_t[8] & v_t[7]) ? v_t + 9'd264 : (v_t >= 264) ? v_t - 9'd264 : v_t;

////////////////   PROMS   ////////////////

reg [7:0] pal[32];
reg [3:0] lut[64];
always @(posedge clk) begin
	if (pal_wr) pal[prom_addr[4:0]] <= prom_data;
	if (lut_wr) lut[prom_addr] <= prom_data[3:0];
end

function [7:0] dac3(input [2:0] b);     // 1k, 470, 220 ohm
	dac3 = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
function [7:0] dac2(input [1:0] b);     // 470, 220 ohm
	dac2 = (b[0] ? 8'h51 : 8'h00) + (b[1] ? 8'hAE : 8'h00);
endfunction

////////////////   FIELD AND STATUS TEXT   ////////////////

reg  [8:0] x, xs;
reg  [7:0] y, ys;
wire [8:0] dot = (h >= 240) ? h - 9'd240 : h + 9'd144;
wire [8:0] sx  = xs - scroll - 9'd16;
wire [5:0] fcol = 6'd63 - sx[8:3];
wire [4:0] row  = 5'd31 - ys[7:3];

reg  [2:0] px;
reg        is_stat, is_blank;
reg  [3:0] scol;
reg        s_half;
reg  [7:0] s_code, code;
reg  [3:0] color, spr_pix;
reg  [1:0] bitx;
reg  [3:0] nib;

always @(posedge clk) case (phase)
	0: begin
		x <= osd_flip ? dot : 9'd287 - dot;
		y <= osd_flip ? line : 8'd255 - line;
	end
	1: begin
		xs <= flip ? 9'd287 - x : x;
		ys <= flip ? 8'd255 - y : y;
	end
	2: begin
		is_stat  <= (xs[8:3] < 3) || (xs[8:3] > 32);
		is_blank <= (xs[8:3] == 2) || (xs[8:3] == 33);
		case (xs[8:3])
			0:       scol <= 1;
			1:       scol <= 0;
			35:      scol <= 14;
			default: scol <= 15;
		endcase
		v_addr <= {fcol[5], row, fcol[4:0]};
		px     <= sx[2:0];
		s_half <= 0;
	end
	3: begin
		s_half <= 1;
		if (is_stat) px <= xs[2:0];
	end
	4: s_code <= s_data;
	5: begin
		// field and status data are both there now
		chr_addr <= {is_stat ? s_code : v_code, px[2], 3'd7 - ys[2:0]};
		color    <= is_stat ? s_data[3:0] : v_col[3:0];
		bitx     <= px[1:0];
	end
	default: ;
endcase

////////////////   SPRITES   ////////////////

// Six sprites are drawn into a line buffer in the horizontal blank. A dot
// that is already set is kept, so the first sprite is on top. The board reads
// sprites 1 and 2 before its line counter steps, so they come one line later;
// the game's program allows for that.
reg  [3:0] lbuf[512];
reg  [3:0] lb_q;
reg  [8:0] lb_a;
reg  [3:0] lb_d;
reg        lb_we;
always @(posedge clk) begin
	if (lb_we) lbuf[lb_a] <= lb_d;
	lb_q <= lbuf[lb_a];
end

reg  [2:0] slot;
reg  [3:0] st, i;
reg  [2:0] pst;
reg        run = 0;
reg        r_line_ok;
reg  [5:0] sp_code;
reg        sp_x8;
reg  [3:0] sp_col;
reg  [9:0] sp_x;
reg  [3:0] sp_row;

reg  [7:0] nline;                                                       // the line to come
`ifdef SIM_MAME                          // MAME's sprite order and lines
wire [2:0] sn    = 3'd7 - slot;
wire [7:0] ny    = osd_flip ? nline : 8'd255 - nline;
`else
wire [2:0] sn    = slot;
wire [7:0] ny    = (osd_flip ? nline : 8'd255 - nline) + (slot < 3 ? 8'd1 : 8'd0);
`endif
wire [7:0] sp_y  = flip ? 8'd240 - s_data : s_data;
wire [7:0] dy    = ny - sp_y;
wire [3:0] ix    = flip ? ~i : i;
wire [9:0] tx    = sp_x + i;
wire [1:0] sbank = 2'd0 - ix[3:2];
wire [5:0] sp_o  = {1'b0, sbank, 3'd0} + (sp_row[3] ? 6'd15 - sp_row : 6'd39 - sp_row);
assign     spr_addr = {sp_code, sp_o};
wire [3:0] sp_nib = lut[{sp_col, spr_q[3'd7 - ix[1:0]], spr_q[3'd3 - ix[1:0]]}];

reg  [4:0] so;                          // sprite RAM offset
assign s_addr = run ? {5'b11111, so} : {row, s_half, scol};

always @(posedge clk) begin
	lb_we <= 0;
	if (h == 144 && phase == 0) begin
		run  <= 1;
		nline <= line + 1'd1;           // the counter steps while the sprites are drawn
		slot <= 1;
		st   <= 0;
	end
	else if (run) begin
		st <= st + 1'd1;
		case (st)
			0: so <= {1'b0, sn, 1'b1};
			1: so <= {1'b1, sn, 1'b1};
			2: begin {sp_code, sp_x8} <= {s_data[7:2], s_data[0]}; so <= {1'b1, sn, 1'b0}; end
			3: begin sp_col <= s_data[3:0]; so <= {1'b0, sn, 1'b0}; end
			4: sp_x <= 10'd256 - s_data + {1'b0, sp_x8, 8'd0};
			5: begin
				r_line_ok <= (dy[7:4] == 0);
				sp_row    <= flip ? ~dy[3:0] : dy[3:0];
				i   <= 0;
				pst <= 0;
			end
			6: begin
				st <= 6;
				if (!r_line_ok) st <= 7;
				pst <= pst + 1'd1;
				lb_a <= tx[8:0];
				if (pst == 3) begin
					lb_d  <= sp_nib;
					lb_we <= (lb_q == 0) && (sp_nib != 0) && (tx < 288);
				end
				if (pst == 4) begin
					pst <= 0;
					i   <= i + 1'd1;
					if (i == 15) st <= 7;
				end
			end
			default: begin
				st   <= 0;
				slot <= slot + 1'd1;
				if (slot == 6) run <= 0;
			end
		endcase
	end
	else if (!hb) begin
		// read the dot, then clear it for the next line
		if (phase == 1) lb_a <= x;
		if (phase == 4) begin
			spr_pix <= lb_q;
			lb_d    <= 0;
			lb_we   <= 1;
		end
	end
end

////////////////   OUTPUT   ////////////////

wire [1:0] pix = {chr_q[3'd7 - bitx], chr_q[3'd3 - bitx]};
// phase 5 sets the character address, the data is there from phase 7
wire [3:0] tnib = (is_stat & is_blank) ? 4'd0 : lut[{color, pix}];
wire [7:0] c    = pal[{1'b0, (!is_stat && spr_pix != 0) ? spr_pix : tnib}];

// Shorter picture, not on the board: for monitors that hide the ends of a line.
// The 288 dots of a line are kept and sent during the next line, in 15/16 or
// 7/8 of their time, in the middle of the place where they were. The length of
// a line, the sync pulses and all the game sees stay as they are.
reg  [7:0] line_ram[1024];
reg  [7:0] kept;
reg  [8:0] n_dot = 0;
reg  [2:0] n_clk = 0;
reg        shown = 0;
always @(posedge clk) begin
	if (ce & ~hb) line_ram[{line[0], dot}] <= c;
	kept <= line_ram[{~line[0], n_dot}];
end

// Dots of 8 and 7 clocks in turn, or of 7: 288 of them take 270 or 252 dots of
// the board, so they start and end together with one.
wire last = (n_clk == ((mode[1] | n_dot[0]) ? 3'd6 : 3'd7));
always @(posedge clk) begin
	n_clk <= last ? 3'd0 : n_clk + 1'd1;
	if (shown & last) begin
		n_dot <= n_dot + 1'd1;
		if (n_dot == 287) shown <= 0;
	end
	if (ce && mode != 0 && h == (mode[1] ? 257 : 248)) begin
		shown <= 1;
		n_dot <= 0;
		n_clk <= 0;
	end
end
assign ce_pix = shown ? last : ce;

wire       o_hb = (mode != 0) ? ~shown : hb;
wire       o_vb = (mode != 0) ? (~v[8] | (line < 17) | (line >= 241)) : vb;
wire [7:0] o    = (mode != 0) ? kept : c;

always @(posedge clk) if (ce_pix) begin
	hblank <= o_hb;
	vblank <= o_vb;
	hsync  <= (h_s >= 176) && (h_s < 208);
	vsync  <= (v_s < 8);
	rgb    <= (o_hb | o_vb) ? 24'd0 : {dac3(o[2:0]), dac3(o[5:3]), dac2(o[7:6])};
end

endmodule
