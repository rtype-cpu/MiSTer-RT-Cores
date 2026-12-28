//============================================================================
//  Panic Road picture
//
//  From back to front: background (map of 16 x 16 tiles in ROM, scrolling in
//  one direction), sprites (16 x 16), background pixels with the front bit,
//  text (32 x 32 of 8 x 8 in RAM). Colours go through lookup PROMs.
//  Every line is put together one line ahead in line buffers.
//
//  MAME_RULES is only for the comparison with MAME, see sim/.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module video
(
	input             clk,         // 48 MHz
	input             ce_pix,
	input       [8:0] h,
	input       [7:0] v,
	input             line_end,
	input             flip,        // added: turns the picture by 180 degrees

	// processor
	input      [11:0] a,
	input      [15:0] din,
	input       [1:0] txt_we,
	output     [15:0] txt_q,
	input      [13:0] scroll_now,
	input       [3:0] ctrl_now,    // 0 sprites, 1 background, 2 turned, 3 text
	input       [2:0] bank_now,

	output     [12:0] obj_a,       // sprite list in the main RAM, word
	input      [15:0] obj_q,

	// map entry for the reading of the walls
	input       [9:0] wx,
	input       [3:0] wy,
	output      [7:0] wmap, watt,

	// ROM loading
	input             rom_wr,
	input      [19:0] rom_addr,
	input       [7:0] rom_data,

	// tiles in the SDRAM
	output reg        rd = 0,
	output reg [18:0] rd_addr,
	input             rd_ack,
	input      [31:0] rd_q,
	input             rd_ok,

	output reg [11:0] rgb          // for the pixel h of the last ce_pix
);

////////////////////   START OF THE BLANKING   ////////////////////

// The game changes scroll and sprites while the picture is shown, so both are taken once per picture
wire snap = line_end && (v == 8'd239);
reg [13:0] scroll = 0; reg [3:0] c = 0; reg [2:0] bank = 0;
always @(posedge clk) if (snap) {scroll, c, bank} <= {scroll_now, ctrl_now, bank_now};

// 2000-3cff, 232 sprites of 32 bytes, 4 in use: tile, attribute, line, position
reg  [8:0] cp = 9'h1D0;            // sprite and word
reg  [8:0] cp_a;
reg        cp_v = 0;
reg [15:0] cp_d;
assign obj_a = {1'b1, cp[8:1], 3'b000, cp[0]};
always @(posedge clk) begin
	if (snap) cp <= 0;
	else if (cp != 9'h1D0) cp <= cp + 1'd1;
	cp_a <= cp; cp_v <= cp != 9'h1D0;
	if (cp_v) cp_d <= obj_q;
end
reg  [7:0] oi = 8'hFF;             // sprite, from the last to the first: the first is in front
wire [31:0] ob;
sdpram #(8, 32) list (.clk(clk), .we(cp_v & cp_a[0]), .waddr(cp_a[8:1]), .d({obj_q, cp_d}), .raddr(oi), .q(ob));

////////////////////   LINE WORK   ////////////////////

`ifdef MAME_RULES
wire turn = flip;
wire [3:0] on = 4'b1011;
`else
wire turn = flip ^ c[2];
wire [3:0] on = c;
`endif

// Work on line n (n = v + 1) starts with line v: first the background, then the sprites
reg        go = 0;
always @(posedge clk) go <= line_end;
wire [7:0] n  = v + 1'd1;
wire [7:0] ny = turn ? ~n : n;
wire       wb = n[0];              // line buffer that is filled, the other one is shown

localparam [2:0] IDLE = 0, MAP = 1, MAP2 = 2, GFX = 3, DRAW = 4, SCAN = 5, OGFX = 6, ODRAW = 7;
reg  [2:0] st = IDLE;
reg  [6:0] t;                      // group of 4 pixels, 0-64
reg  [1:0] px;
reg [31:0] pix;
reg  [3:0] tcol;
wire [11:0] mx = scroll[13:2] + t;
wire [7:0] map_q, att_q;
wire       map_rom = rom_wr && rom_addr[19:15] == 5'b1101_1;            // D8000, DC000
wire [13:0] map_a = {mx[11:5], ny[7:4], mx[4:2]};
wire [13:0] wal_a = {wx[9:3], wy, wx[2:0]};
rom2 #(14) map (.clk(clk), .we(map_rom & ~rom_addr[14]), .waddr(rom_addr[13:0]), .d(rom_data), .raddr_a(map_a), .q_a(map_q), .raddr_b(wal_a), .q_b(wmap));
rom2 #(14) att (.clk(clk), .we(map_rom &  rom_addr[14]), .waddr(rom_addr[13:0]), .d(rom_data), .raddr_a(map_a), .q_a(att_q), .raddr_b(wal_a), .q_b(watt));

// Four pixels of a tile: the data lines of 2a, 2b, 2c and 2d are mixed by the custom chips
wire [7:0] qa = pix[7:0], qb = pix[15:8], qc = pix[23:16];
wire [3:0] tf = {qa[2], qa[7], qa[5], qa[0]};
wire [3:0] t3 = {qc[3], qb[5], qb[7], qc[4]}, t2 = {qb[4], qc[2], qc[5], qb[3]}, t1 = {qb[6], qc[6], qc[1], qb[2]}, t0 = {qb[0], qc[7], qb[1], qc[0]};
wire [1:0] pn = ~px;
wire [8:0] bg_px = {tf[pn], tcol, t3[pn], t2[pn], t1[pn], t0[pn]};
wire [8:0] bx = {t, px} - {7'd0, scroll[1:0]};
wire       bg_we = (st == DRAW) && !bx[8];

// Sprites: 2j and 2k
reg  [8:0] ox;
reg  [3:0] orow, ocol;
reg [10:0] otile;
reg  [1:0] oq;
reg        ohalf, sc = 0;
wire [7:0] dy = ny - ob[23:16];
wire [15:0] ow = ohalf ? rd_q[31:16] : rd_q[15:0];
reg [15:0] opix;
wire [7:0] qj = opix[7:0], qk = opix[15:8];
wire [3:0] o3 = {qj[3], qk[5], qk[7], qj[4]}, o2 = {qk[4], qj[2], qj[5], qk[3]}, o1 = {qk[6], qj[6], qj[1], qk[2]}, o0 = {qk[0], qj[7], qk[1], qj[0]};
wire [3:0] open = {o3[pn], o2[pn], o1[pn], o0[pn]};
wire [8:0] obx = ox + {oq, px};
wire       obj_we;

always @(posedge clk) begin
	if (rd_ack) rd <= 0;
	case (st)
	MAP:  st <= MAP2;
	MAP2: begin
		rd <= 1; rd_addr <= {1'b0, att_q[2:0], map_q[7:6], ny[3:0], map_q[5:0], mx[0], mx[1], 1'b0};
		tcol <= att_q[7:4]; st <= GFX;
	end
	GFX:  if (rd_ok) begin pix <= rd_q; px <= 0; st <= DRAW; end
	DRAW: begin
		px <= px + 1'd1;
		if (px == 3) begin
			t <= t + 1'd1; st <= MAP;
			if (t == 7'd64) begin st <= SCAN; oi <= 8'd231; sc <= 0; end
		end
	end
	SCAN: begin
		sc <= ~sc;
		if (sc) begin
			if (!dy[7:4] && ob[31:16] != 0) begin
				orow <= ob[15] ? ~dy[3:0] : dy[3:0];
				otile <= {bank, ob[7:0]}; ocol <= ob[11:8]; ox <= {ob[14], ob[31:24]};    // bit 6 of the attribute: 256 to the left
				oq <= 0; st <= OGFX; rd <= 1;
				rd_addr <= {2'b10, bank, ob[7:0], ob[15] ? ~dy[3:2] : dy[3:2], 2'd0, ob[15] ? ~dy[1:0] : dy[1:0]};
				ohalf <= ob[15] ? ~dy[0] : dy[0];
			end else if (oi == 0) st <= IDLE;
			else oi <= oi - 1'd1;
		end
	end
	OGFX: if (rd_ok) begin opix <= ow; px <= 0; st <= ODRAW; end
	ODRAW: begin
		px <= px + 1'd1;
		if (px == 3) begin
			oq <= oq + 1'd1;
			if (oq != 3) begin
				rd <= 1; rd_addr <= {2'b10, otile, orow[3:2], oq + 2'd1, orow[1:0]}; st <= OGFX;
			end else begin
				st <= (oi == 0) ? IDLE : SCAN; oi <= oi - 1'd1; sc <= 0;
			end
		end
	end
	default: ;
	endcase
	if (go) begin
		st <= MAP; t <= 0;
`ifdef VERILATOR
		if (st != IDLE) late <= late + 1;
`endif
	end
end
`ifdef VERILATOR
int used /* verilator public_flat_rd */ = 0, most /* verilator public_flat_rw */ = 0;
always @(posedge clk) begin if (go) used <= 0; else if (st != IDLE) used <= used + 1; if (used > most) most <= used; end
int late /* verilator public_flat_rw */ = 0;
`endif

////////////////////   TEXT   ////////////////////

reg  [8:0] tx = 9'h100;            // 0-255: pixel that is made
reg  [2:0] ts = 0;                 // steps before the 8 pixels of a character
reg        td = 0;
reg  [8:0] code;
reg  [2:0] tset;
reg        thalf;
reg [15:0] tw;
wire [15:0] txt_b, txt_l, chr;
wire [10:0] txt_rd = {ny[7:3], tx[7:3], ts[0]};
always @(posedge clk) begin
	ts <= ts + 1'd1;
	if (td) begin
		tx <= tx + 1'd1;
		if (tx[1:0] == 3) begin td <= 0; ts <= tx[2] ? 3'd0 : 3'd3; thalf <= ~tx[2]; end
	end else if (~tx[8]) case (ts)
		3'd1: code[7:0] <= txt_b[7:0];
		3'd2: {code[8], tset} <= txt_b[3:0];
		3'd5: begin tw <= chr; td <= 1; end
		default: ;
	endcase
	if (go) begin tx <= 0; ts <= 0; td <= 0; thalf <= 0; end
end
wire       txt_rom = rom_wr && (rom_addr[19:14] == 6'b1110_00);         // E0000
wire [12:0] chr_a = {code[8:2], ny[1], ny[2], ny[0], thalf, code[1], code[0]};
sdpram #(13) chr0 (.clk(clk), .we(txt_rom & ~rom_addr[0]), .waddr(rom_addr[13:1]), .d(rom_data), .raddr(chr_a), .q(chr[7:0]));
sdpram #(13) chr1 (.clk(clk), .we(txt_rom &  rom_addr[0]), .waddr(rom_addr[13:1]), .d(rom_data), .raddr(chr_a), .q(chr[15:8]));
wire [7:0] ca = tw[7:0], cb = tw[15:8];                                 // 13f, 15f
wire [3:0] x3 = {ca[1], ca[4], cb[7], cb[3]}, x2 = {ca[0], ca[5], cb[6], cb[2]}, x1 = {ca[3], ca[6], cb[1], cb[5]}, x0 = {ca[2], ca[7], cb[4], cb[0]};
wire [1:0] tn = ~tx[1:0];
wire [6:0] txt_px = {tset, x3[tn], x2[tn], x1[tn], x0[tn]};

dpram #(11) txt0 (.clk(clk), .we_a(txt_we[0]), .addr_a(a[11:1]), .d_a(din[7:0]),  .q_a(txt_q[7:0]),  .addr_b(txt_rd), .q_b(txt_l[7:0]));
dpram #(11) txt1 (.clk(clk), .we_a(txt_we[1]), .addr_a(a[11:1]), .d_a(din[15:8]), .q_a(txt_q[15:8]), .addr_b(txt_rd), .q_b(txt_l[15:8]));
`ifdef MAME_RULES
reg [15:0] txt_s [0:2047] /* verilator public_flat_rw */;      // the text of the start of the blanking, copied by the test program
reg [15:0] txt_r;
always @(posedge clk) txt_r <= txt_s[txt_rd];
assign txt_b = txt_r;
`else
// A character that is read in the clock of its writing: the new one is taken past the memory
reg  [1:0] hit = 0; reg [15:0] fresh;
always @(posedge clk) begin hit <= txt_we & {2{a[11:1] == txt_rd}}; fresh <= din; end
assign txt_b = {hit[1] ? fresh[15:8] : txt_l[15:8], hit[0] ? fresh[7:0] : txt_l[7:0]};
`endif

////////////////////   LINE BUFFERS   ////////////////////

wire [7:0] x = turn ? ~h[7:0] : h[7:0];
wire [8:0] bg0, bg1;
wire [7:0] ob0, ob1;
wire [6:0] tx0, tx1;
wire       dl = v[0];              // the shown buffer
sdpram #(8, 9) lb_bg0 (.clk(clk), .we(bg_we & ~wb), .waddr(bx[7:0]), .d(bg_px), .raddr(x), .q(bg0));
sdpram #(8, 9) lb_bg1 (.clk(clk), .we(bg_we &  wb), .waddr(bx[7:0]), .d(bg_px), .raddr(x), .q(bg1));
sdpram #(8, 7) lb_tx0 (.clk(clk), .we(td & ~wb), .waddr(tx[7:0]), .d(txt_px), .raddr(x), .q(tx0));
sdpram #(8, 7) lb_tx1 (.clk(clk), .we(td &  wb), .waddr(tx[7:0]), .d(txt_px), .raddr(x), .q(tx1));

// Which sprite pixels are transparent says the PROM 10J (bit 6), so it is looked up before the buffer
wire       prom_wr = rom_wr && (rom_addr[19:11] == 9'b1110_0110_0);     // E6000
wire [6:0] opal;
reg        ov = 0; reg [8:0] ovx;
always @(posedge clk) begin ov <= (st == ODRAW); ovx <= obx; end
sdpram #(8, 7) clut_ob (.clk(clk), .we(prom_wr && rom_addr[10:8] == 5), .waddr(rom_addr[7:0]), .d(rom_data[6:0]), .raddr({ocol, open}), .q(opal));
assign obj_we = ov && !ovx[8] && !opal[6];
// The sprite buffer is emptied behind the beam
wire clr = ce_pix & ~h[8];
sdpram lb_ob0 (.clk(clk), .we(wb ? clr : obj_we), .waddr(wb ? x : ovx[7:0]), .d(wb ? 8'd0 : {2'b10, opal[5:0]}), .raddr(x), .q(ob0));
sdpram lb_ob1 (.clk(clk), .we(wb ? obj_we : clr), .waddr(wb ? ovx[7:0] : x), .d(wb ? {2'b10, opal[5:0]} : 8'd0), .raddr(x), .q(ob1));

////////////////////   COLOURS   ////////////////////

wire [8:0] bq = dl ? bg1 : bg0;
wire [6:0] tq, bpal;
sdpram #(8, 7) clut_tx (.clk(clk), .we(prom_wr && rom_addr[10:8] == 3), .waddr(rom_addr[7:0]), .d(rom_data[6:0]), .raddr({1'b0, dl ? tx1 : tx0}), .q(tq));
sdpram #(8, 7) clut_bg (.clk(clk), .we(prom_wr && rom_addr[10:8] == 4), .waddr(rom_addr[7:0]), .d(rom_data[6:0]), .raddr(bq[7:0]), .q(bpal));

reg       bfront;
reg [7:0] oq2;
always @(posedge clk) begin bfront <= bq[8]; oq2 <= dl ? ob1 : ob0; end
reg [7:0] pal_a; reg pal_on;
always @* begin
	pal_on = 1;
	if      (on[3] & ~tq[6])                     pal_a = {2'b10, tq[5:0]};
	else if (on[1] & bfront)                     pal_a = {2'b00, bpal[5:0]};
	else if (on[0] & oq2[7])                     pal_a = {2'b01, oq2[5:0]};
	else begin                                   pal_a = {2'b00, bpal[5:0]}; pal_on = on[1]; end
end
wire [3:0] cr, cg, cb_;
reg        con;
always @(posedge clk) con <= pal_on;
sdpram #(8, 4) red   (.clk(clk), .we(prom_wr && rom_addr[10:8] == 0), .waddr(rom_addr[7:0]), .d(rom_data[3:0]), .raddr(pal_a), .q(cr));
sdpram #(8, 4) green (.clk(clk), .we(prom_wr && rom_addr[10:8] == 1), .waddr(rom_addr[7:0]), .d(rom_data[3:0]), .raddr(pal_a), .q(cg));
sdpram #(8, 4) blue  (.clk(clk), .we(prom_wr && rom_addr[10:8] == 2), .waddr(rom_addr[7:0]), .d(rom_data[3:0]), .raddr(pal_a), .q(cb_));
always @(posedge clk) if (ce_pix) rgb <= con ? {cr, cg, cb_} : 12'd0;

endmodule

// ROM with two readers: written over port a, only while the game stands still
module rom2 #(parameter AW = 14) (
	input clk, we, input [AW-1:0] waddr, input [7:0] d,
	input [AW-1:0] raddr_a, output [7:0] q_a, input [AW-1:0] raddr_b, output [7:0] q_b
);
dpram #(AW) m (.clk(clk), .we_a(we), .addr_a(we ? waddr : raddr_a), .d_a(d), .q_a(q_a), .addr_b(raddr_b), .q_b(q_b));
endmodule
