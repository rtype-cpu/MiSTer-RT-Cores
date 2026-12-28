//
// Galaxy Gunners picture: 1024 sprites of 16x16 with 64 colours, no tile layers.
// At the start of the vertical blanking the sprite tables and the palette are read in one go. The
// picture is then drawn into one frame buffer while the other one is shown, so it appears one
// frame later.
//
module video (
	input             clk,          // 48 MHz
	input             ce_pix,       // 8 MHz
	input             long_frame,   // 272 lines instead of 262
	input             flip,
	input       [3:0] h_adj, v_adj, // signed, moves the picture

	// main processor
	input      [16:0] cpu_a,
	input       [7:0] cpu_d,
	input             we_pal, we_spr, we_spr2,
	output      [7:0] q_pal, q_spr, q_spr2,

	// tile rows from the SDRAM
	output reg        gfx_req,
	output     [17:0] gfx_addr,
	input             gfx_ack,
	input      [95:0] gfx_q,
	input             gfx_ok,

	output reg        vbl_start,    // one clock
	output reg        busy_copy,    // tables are being read
	output reg        late,         // drawing did not end in time (simulation)
	output reg [14:0] rgb,
	output reg        hblank, vblank, hsync, vsync
);

//-------------------------------------------------------------------------------- Timing
// 512 clocks a line = 15.625 kHz, 262 lines = 59.64 Hz, 272 lines = 57.44 Hz
reg [8:0] h = 0, v = 0;
// New settings are taken over in the middle of the picture, far from both syncs, so no pulse is cut or doubled
reg  [3:0] h_set = 0, v_set = 0;
reg        long_set = 0;
always @(posedge clk) if (ce_pix && h == 9'd0 && v == 9'd128) begin h_set <= h_adj; v_set <= v_adj; long_set <= long_frame; end
wire [8:0] last = long_set ? 9'd271 : 9'd261;
wire signed [9:0] ha = $signed({{6{h_set[3]}}, h_set}) * 10'sd4;
wire signed [4:0] va = $signed({v_set[3], v_set});
// The sync starts and ends inside a line, after the picture. It has to be over before the first line of the picture:
// the short frame has 6 lines without picture, 3 of them sync, so it moves by one line; the long frame by 6.
wire signed [4:0] vl = long_set ? 5'sd6 : 5'sd1;
wire signed [4:0] vm = va > vl ? vl : va < -vl ? -vl : va;
wire [8:0] hs0 = 9'd398 - ha[8:0];
wire [8:0] vs0 = (long_set ? 9'd262 : 9'd257) - {{4{vm[4]}}, vm};
wire       act = h < 9'd352 & ~v[8];

always @(posedge clk) begin
	vbl_start <= 0;
	if (ce_pix) begin
		h <= h + 1'd1;
		if (h == 9'd511) begin
			v <= v == last ? 9'd0 : v + 1'd1;
			if (v == 9'd255) vbl_start <= 1;
		end
	end
end

//-------------------------------------------------------------------------------- Tables
// 54000 list, 8 bytes each; 56000 index of each sprite; 56400 offsets; 60000 more offsets
wire list_cs = cpu_a[13:0] <  14'h2000;
wire indx_cs = cpu_a[13:0] >= 14'h2000 && cpu_a[13:0] < 14'h2400;
wire offs_cs = cpu_a[13:0] >= 14'h2400 && cpu_a[13:0] < 14'h2800;
reg  [9:0] n;
wire [7:0] l [0:7], lq [0:7], o [0:3], oq [0:3], s [0:3], sq [0:3];
wire [7:0] ix, ixq, pl, ph, plq, phq;
reg  [2:0] a_l;
reg  [1:0] cs_r;
reg  [7:0] copy_n;
wire [13:0] s_a = {o[2][5:0], o[3]};
genvar i;
generate
	for (i = 0; i < 8; i++) begin : list
		dpram #(10) ram (.clk, .we_a(we_spr & list_cs & cpu_a[2:0] == i), .addr_a(cpu_a[12:3]), .d_a(cpu_d), .q_a(lq[i]), .addr_b(n), .q_b(l[i]));
	end
	for (i = 0; i < 4; i++) begin : offs
		dpram #(8) ram (.clk, .we_a(we_spr & offs_cs & cpu_a[1:0] == i), .addr_a(cpu_a[9:2]), .d_a(cpu_d), .q_a(oq[i]), .addr_b(ix), .q_b(o[i]));
		dpram #(14) ram2 (.clk, .we_a(we_spr2 & cpu_a[1:0] == i), .addr_a(cpu_a[15:2]), .d_a(cpu_d), .q_a(sq[i]), .addr_b(s_a), .q_b(s[i]));
	end
endgenerate
dpram #(10) indx (.clk, .we_a(we_spr & indx_cs), .addr_a(cpu_a[9:0]), .d_a(cpu_d), .q_a(ixq), .addr_b(n), .q_b(ix));
dpram #(8) pal_l (.clk, .we_a(we_pal & ~cpu_a[0]), .addr_a(cpu_a[8:1]), .d_a(cpu_d), .q_a(plq), .addr_b(copy_n), .q_b(pl));
dpram #(8) pal_h (.clk, .we_a(we_pal &  cpu_a[0]), .addr_a(cpu_a[8:1]), .d_a(cpu_d), .q_a(phq), .addr_b(copy_n), .q_b(ph));
always @(posedge clk) begin
	a_l  <= cpu_a[2:0];
	cs_r <= {offs_cs, indx_cs};
end
assign q_spr  = cs_r[1] ? oq[a_l[1:0]] : cs_r[0] ? ixq : lq[a_l];
assign q_spr2 = sq[a_l[1:0]];
assign q_pal  = a_l[0] ? phq : plq;

//-------------------------------------------------------------------------------- Reading the tables, one sprite per clock
reg   [4:0] run = 0;                // [0] n is valid, [1] list and index, [2] offsets, [3] far offsets, [4] sum
reg  [39:0] l1, l2;                 // attribute, x, code (2 bytes), y
reg  [31:0] o2;
wire [15:0] yo  = o2[23] ? {s[1], s[0]} : {7'd0, o2[24], o2[15:8]};
wire  [8:0] xo  = o2[23] ? {s[3][0], s[2]} : {o2[16], o2[7:0]};
wire  [8:0] xs  = {l2[39], l2[31:24]} + xo;
wire  [8:0] ys  = {l2[38], l2[7:0]} + yo[8:0];
reg  [16:0] c3;
reg signed [9:0] x3, y3;
reg         fx3, fy3;
reg   [1:0] col3;
reg  [10:0] cnt;                    // visible sprites of this frame
wire        vis = (x3 > -10'sd16) & (x3 < 10'sd352) & (y3 > -10'sd16);

// the 9216 tiles repeat
function [3:0] mod9(input [6:0] a);
	reg [6:0] b;
	begin
		b = a >= 7'd72 ? a - 7'd72 : a;
		if (b >= 7'd36) b = b - 7'd36;
		if (b >= 7'd18) b = b - 7'd18;
		if (b >= 7'd9)  b = b - 7'd9;
		mod9 = b[3:0];
	end
endfunction

reg         front = 0;              // shown buffer
reg   [9:0] k;
wire [36:0] rec;
sdpram #(10, 37) recs (.clk, .we(run[4] & vis), .waddr(cnt[9:0]), .d({x3, y3[8:0], fx3, fy3, col3, mod9(c3[16:10]), c3[9:0]}), .raddr(k), .q(rec));

reg         prun = 0, pwr = 0;
reg   [7:0] copy_w;
reg   [8:0] pal_ra;
wire [14:0] pal_q;
sdpram #(9, 15) pal_show (.clk, .we(pwr), .waddr({~front, copy_w}), .d({ph[6:0], pl}), .raddr(pal_ra), .q(pal_q));

always @(posedge clk) begin
	run <= {run[3:0], 1'b0};
	if (run[0]) begin
		n <= n + 1'd1;
		if (n != 10'h3FF) run[0] <= 1;
	end
	l1 <= {l[1], l[0], l[2], l[3], l[4]};
	l2 <= l1;
	o2 <= {o[3], o[2], o[1], o[0]};
	x3 <= {xs >= 9'h180, xs};
	y3 <= {ys[8], ys};
	c3 <= {1'b0, l2[23:8]} + (o2[23] ? yo[13:9] : 5'd0);
	fy3 <= l2[36] ^ (o2[23] & yo[14]);
	fx3 <= l2[37] ^ (o2[23] & yo[15]);
	col3 <= l2[33:32];
	if (run[4] & vis) cnt <= cnt + 1'd1;

	pwr <= prun; copy_w <= copy_n;
	if (prun) begin
		copy_n <= copy_n + 1'd1;
		if (copy_n == 8'hFF) prun <= 0;
	end
	busy_copy <= |run | prun;
	if (vbl_start) begin
		run <= 5'd1; n <= 0; cnt <= 0; prun <= 1; copy_n <= 0; busy_copy <= 1; front <= ~front;
	end
end

//-------------------------------------------------------------------------------- Drawing
localparam [2:0] D_IDLE = 0, D_REC = 1, D_ROW = 2, D_WAIT = 3, D_PIX = 4;
reg  [2:0] ds = D_IDLE;
reg  [3:0] row, px;
wire signed [9:0] rx = rec[36:27];
wire signed [9:0] ry = {rec[26], rec[26:18]};
wire       rfx = rec[17], rfy = rec[16];
wire signed [9:0] sy = ry + $signed({6'd0, row});
wire signed [9:0] sx = rx + $signed({6'd0, px});
wire [3:0] src = px ^ {4{rfx}};
assign gfx_addr = {rec[13:0], row ^ {4{rfy}}};

// 3 bytes hold 4 pixels: words 0-3 have the first two bytes of each group, words 4-5 the third
wire [15:0] w01 = gfx_q[{1'b0, src[3:2], 4'd0} +: 16];
wire  [7:0] w2  = gfx_q[{2'b10, src[3:2], 3'd0} +: 8];
wire [23:0] grp = {w01[7:0], w01[15:8], w2};
wire  [5:0] pen = src[1] ? (src[0] ? grp[23:18] : grp[17:12]) : (src[0] ? grp[11:6] : grp[5:0]);

reg        dw;
reg [16:0] da;
reg  [7:0] dd;
always @(posedge clk) begin
	dw <= 0;
	case (ds)
	D_IDLE: if (run[4] & ~run[3]) begin k <= 0; ds <= D_REC; end
	D_REC: begin                    // cnt and rec become valid
		row <= 0; px <= px + 1'd1;
		if (px == 4'd2) begin
			px <= 0;
			ds <= {1'b0, k} == cnt ? D_IDLE : D_ROW;
		end
	end
	D_ROW: if (sy[9:8] != 0) begin
		row <= row + 1'd1;
		if (row == 4'd15) begin k <= k + 1'd1; ds <= k == 10'h3FF ? D_IDLE : D_REC; end
	end else begin
		gfx_req <= 1; ds <= D_WAIT;
	end
	D_WAIT: begin
		if (gfx_ack) gfx_req <= 0;
		if (gfx_ok) ds <= D_PIX;
	end
	D_PIX: begin
		dw <= pen != 0 && sx >= 0 && sx < 10'sd352;
		da <= {sx[8:5], sy[7:0], sx[4:0]};
		dd <= {rec[15:14], pen};
		px <= px + 1'd1;
		if (px == 4'd15) begin
			row <= row + 1'd1; ds <= D_ROW;
			if (row == 4'd15) begin k <= k + 1'd1; ds <= k == 10'h3FF ? D_IDLE : D_REC; end
		end
	end
	default: ds <= D_IDLE;
	endcase
	late <= 0;
	if (vbl_start) begin
		late <= ds != D_IDLE; ds <= D_IDLE; gfx_req <= 0; px <= 0;
	end
end

//-------------------------------------------------------------------------------- Showing, and clearing what was shown
reg  [5:0] ce_d;
reg [16:0] ra;
wire [8:0] mx = flip ? 9'd351 - h : h;
wire [7:0] my = flip ? ~v[7:0] : v[7:0];
wire [7:0] fq [0:1];
generate
	for (i = 0; i < 2; i++) begin : fb
		sdpram #(17, 8, 90112) ram (.clk, .we(front == i ? ce_d[3] & act : dw), .waddr(front == i ? ra : da),
			.d(front == i ? 8'd0 : dd), .raddr(ra), .q(fq[i]));
	end
endgenerate
always @(posedge clk) begin
	ce_d <= {ce_d[4:0], ce_pix};
	ra <= {mx[8:5], my, mx[4:0]};
	if (ce_d[2]) pal_ra <= {front, act ? fq[front] : 8'd0};
	if (ce_pix) begin
		rgb    <= act ? pal_q : 15'd0;
		hblank <= h >= 9'd352;
		vblank <= v[8];
		hsync  <= h >= hs0 && h < hs0 + 9'd37;
		if (h == hs0) vsync <= v >= vs0 && v < vs0 + 9'd3;
	end
end
endmodule
