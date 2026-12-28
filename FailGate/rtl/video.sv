//============================================================================
//  Fail Gate picture
//
//  From back to front: background and foreground (scrolling maps of 16 x 16
//  tiles in ROM), sprites (128 of 16 x 16), text (32 x 32 of 8 x 8 in RAM).
//  Each has 16 colour sets of 16 (text: of 4) that go through a lookup PROM.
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
	input      [15:0] a,
	input       [7:0] din,
	input             txt_we, pal_we, ext_we, obj_we, reg_we,
	input             obj_copy,    // write to dc19: the sprite list is complete
	input       [7:0] ctrl,        // dc11: 0 sprites on, 1 foreground off, 2 background off, 3 text on, 7:6 background bank
	output      [7:0] txt_q, pal_q, ext_q, obj_q,

	// ROM loading
	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,

	// maps and tiles in the SDRAM
	output reg        rd = 0,
	output reg [18:0] rd_addr,
	input             rd_ack,
	input      [31:0] rd_q,
	input             rd_ok,

	output reg [11:0] rgb          // for the pixel h of the last ce_pix
);

////////////////////   REGISTERS   ////////////////////

// Scroll: 2 bytes for each direction. The low byte holds bits 7-1 of the
// position and in its top bit bit 0, the high byte has its halves swapped.
reg [7:0] r1, r2, r5, r6, r9, ra, rd_, re;
always @(posedge clk) if (reg_we) case (a[3:0])
	4'h1: r1 <= din;  4'h2: r2 <= din;
	4'h5: r5 <= din;  4'h6: r6 <= din;
	4'h9: r9 <= din;  4'hA: ra <= din;
	4'hD: rd_ <= din; 4'hE: re <= din;
	default: ;
endcase
`ifdef VERILATOR
initial {r1, r2, r5, r6, r9, ra, rd_, re} = 0;
`endif
function [15:0] position(input [7:0] hi, input [7:0] lo);
	position = {hi[3:0], hi[7:4], lo[6:0], lo[7]};
endfunction

wire [14:0] bg_x_now = position(r1, r2);
wire  [9:0] bg_y_now = position(r5, r6) + {ctrl[7:6], 8'd0};
wire [11:0] fg_x_now = position(r9, ra);
wire [10:0] fg_y_now = position(rd_, re);

`ifdef MAME_RULES
// MAME draws the whole picture at once at the start of the blanking
reg [14:0] bg_x; reg [9:0] bg_y; reg [11:0] fg_x; reg [10:0] fg_y; reg [7:0] c;
wire snap = line_end && (v == 8'd239);
always @(posedge clk) if (snap) {bg_x, bg_y, fg_x, fg_y, c} <= {bg_x_now, bg_y_now, fg_x_now, fg_y_now, ctrl};
`else
wire [14:0] bg_x = bg_x_now;
wire  [9:0] bg_y = bg_y_now;
wire [11:0] fg_x = fg_x_now;
wire [10:0] fg_y = fg_y_now;
wire  [7:0] c    = ctrl;
`endif

////////////////////   MAPS   ////////////////////

// Work on line n (n = v + 1) starts with line v
reg        go = 0;
always @(posedge clk) go <= line_end;
wire [7:0] n  = v + 1'd1;
wire [7:0] ny = flip ? ~n : n;
wire       wb = n[0];              // line buffer that is filled, the other one is shown

localparam [1:0] IDLE = 0, MAP = 1, GFX = 2, DRAW = 3;
reg  [1:0] st = IDLE;
reg        layer;                  // 0 background, 1 foreground
reg  [4:0] t;                      // tile on the line, 0-16
reg        half;
reg  [2:0] px;
reg [10:0] tile;
reg  [3:0] tcol;
reg [31:0] pix;
reg        next = 0;               // ask for the next map entry

wire [14:0] sx  = layer ? {3'd0, fg_x} : bg_x;
wire [10:0] sy  = layer ? fg_y + ny : {1'b0, bg_y + ny};
wire [10:0] col = sx[14:4] + t;
wire [18:0] bg_map = {2'b00, sy[9:8], col[10:4], sy[7:4], col[3:0]};                  // 00000
wire [18:0] fg_map = {4'b1100, sy[10:8], col[7:4], sy[7:4], col[3:0]};                // C0000
wire [15:0] entry  = rd_addr[0] ? rd_q[31:16] : rd_q[15:0];
wire signed [9:0] bx = $signed({1'b0, t, half, px}) - $signed({6'd0, sx[3:0]});
// four pixels in two bytes: bits 7-4 and 3-0 are planes, highest plane first
wire [15:0] pw  = px[2] ? pix[31:16] : pix[15:0];
wire  [1:0] pn  = ~px[1:0];
wire  [3:0] pen = {pw[{2'b01, pn}], pw[{2'b00, pn}], pw[{2'b11, pn}], pw[{2'b10, pn}]};
wire        map_we = (st == DRAW) && !bx[9:8];

always @(posedge clk) begin
	if (rd_ack) rd <= 0;
	case (st)
	MAP: if (rd_ok) begin
		tile <= {entry[6:4], entry[15:8]}; tcol <= entry[3:0]; half <= 0;
		rd <= 1; rd_addr <= {layer ? 2'b10 : 2'b01, entry[6:4], entry[15:8], 1'b0, sy[3:0], 1'b0};   // 80000, 40000
		st <= GFX;
	end
	GFX: if (rd_ok) begin pix <= rd_q; px <= 0; st <= DRAW; end
	DRAW: begin
		px <= px + 1'd1;
		if (px == 7) begin
			half <= 1;
			if (~half) begin
				rd <= 1; rd_addr <= {layer ? 2'b10 : 2'b01, tile, 1'b1, sy[3:0], 1'b0};
				st <= GFX;
			end else begin
				t <= t + 1'd1; st <= MAP;
				if (t == 16) begin t <= 0; layer <= 1; end
				if (t == 16 && layer) st <= IDLE;
				else next <= 1;
			end
		end
	end
	default: ;
	endcase
	if (next) begin next <= 0; rd <= 1; rd_addr <= layer ? fg_map : bg_map; end
	if (go) begin st <= MAP; layer <= 0; t <= 0; next <= 1; end
end

////////////////////   TEXT   ////////////////////

reg  [8:0] tx = 9'h100;            // 0-255: pixel that is made
reg  [2:0] ts = 0;                 // steps before the 8 pixels of a character
reg        td = 0;
reg  [7:0] code;
reg  [4:0] attr;
reg [15:0] tw;
wire [7:0] txt_b;
wire [15:0] chr;
wire [10:0] txt_rd = {ny[7:3], tx[7:3], ts[0]};
always @(posedge clk) begin
	ts <= ts + 1'd1;
	if (td) begin
		tx <= tx + 1'd1;
		if (tx[2:0] == 7) begin td <= 0; ts <= 0; end
	end else if (~tx[8]) case (ts)
		3'd1: code <= txt_b;
		3'd2: attr <= {txt_b[5], txt_b[3:0]};
		3'd4: begin tw <= chr; td <= 1; end
		default: ;
	endcase
	if (go) begin tx <= 0; ts <= 0; td <= 0; end
end
wire [1:0] tn     = ~tx[1:0];
wire [7:0] tb     = tx[2] ? tw[7:0] : tw[15:8];
wire [5:0] txt_px = {attr[3:0], tb[{1'b1, tn}], tb[{1'b0, tn}]};

wire txt_rom = rom_wr && (rom_addr[20:13] == 8'b1_0001_001);          // 112000
sdpram #(12) chr0 (.clk(clk), .we(txt_rom & ~rom_addr[0]), .waddr(rom_addr[12:1]), .d(rom_data), .raddr({code, attr[4], ny[2:0]}), .q(chr[7:0]));
sdpram #(12) chr1 (.clk(clk), .we(txt_rom &  rom_addr[0]), .waddr(rom_addr[12:1]), .d(rom_data), .raddr({code, attr[4], ny[2:0]}), .q(chr[15:8]));

////////////////////   SPRITES   ////////////////////

// The list is copied to a buffer when the program says so, once per picture
// at the start of the blanking. The buffer is shown.
wire [7:0] obj_b;
reg  [9:0] cp = 10'h200;
reg  [8:0] cp_a;
reg        cp_v = 0;
reg [23:0] cp_d;
always @(posedge clk) begin
`ifdef MAME_RULES
	if (snap) cp <= 0;
`else
	if (obj_copy) cp <= 0;
`endif
	else if (~cp[9]) cp <= cp + 1'd1;
	cp_a <= cp[8:0]; cp_v <= ~cp[9];
	if (cp_v) cp_d <= {obj_b, cp_d[23:8]};
end
wire [31:0] ob;                    // x, y, attribute, tile
reg   [7:0] oi = 8'hFF;            // sprite, from the last to the first: the first is in front
reg   [1:0] os = 0;
reg   [4:0] ox;
reg   [3:0] orow;
reg         od = 0, od2 = 0;
reg   [3:0] ox2;
reg   [3:0] ocol;
reg   [9:0] otile;
reg   [8:0] opos;
sdpram #(7, 32) buffer (.clk(clk), .we(cp_v && cp_a[1:0] == 3), .waddr(cp_a[8:2]), .d({obj_b, cp_d}), .raddr(oi[6:0]), .q(ob));

wire [7:0] dy  = ny - ob[23:16];
`ifdef MAME_RULES
wire       hit = !dy[7:4] && !ob[15];     // MAME leaves out sprites with bit 7
`else
wire       hit = !dy[7:4];
`endif
always @(posedge clk) begin
	os <= os + 1'd1;
	od2 <= od; ox2 <= ox[3:0];
	if (od) begin
		ox <= ox + 1'd1;
		if (ox == 15) begin od <= 0; os <= 0; end
	end else if (~oi[7] && os == 2) begin
		os <= 0; oi <= oi - 1'd1;
		if (hit) begin
			od <= 1; ox <= 0; orow <= dy[3:0];
			otile <= {ob[13:12], ob[7:0]}; ocol <= ob[11:8];
			opos <= {ob[15], ob[31:24]};                                  // bit 7 of the attribute: left of the picture
		end
	end else if (~oi[7] && os == 0 && od2) os <= 0;
	if (go) begin oi <= 8'd127; os <= 0; od <= 0; od2 <= 0; end
end
wire [15:0] ow;
wire [15:0] orom_a = {otile, ox[3], orow, ox[2]};
wire        obj_rom = rom_wr && (rom_addr[20:16] == 5'h0D || rom_addr[20:16] == 5'h0E);   // D0000
wire [16:0] orom_w = {rom_addr[16] ^ 1'b1, rom_addr[15:0]};
sdpram #(16) obj0 (.clk(clk), .we(obj_rom & ~rom_addr[0]), .waddr(orom_w[16:1]), .d(rom_data), .raddr(orom_a), .q(ow[7:0]));
sdpram #(16) obj1 (.clk(clk), .we(obj_rom &  rom_addr[0]), .waddr(orom_w[16:1]), .d(rom_data), .raddr(orom_a), .q(ow[15:8]));
wire [1:0] on_   = ~ox2[1:0];
wire [3:0] open  = {ow[{2'b01, on_}], ow[{2'b00, on_}], ow[{2'b11, on_}], ow[{2'b10, on_}]};
reg  [3:0] ocol2; reg [8:0] opos2;
always @(posedge clk) {ocol2, opos2} <= {ocol, opos};
wire [8:0] obx   = opos2 + ox2;
wire       obj_px_we = od2 && !obx[8] && (open != 0);

////////////////////   LINE BUFFERS   ////////////////////

wire [7:0] x = flip ? ~h[7:0] : h[7:0];
wire [7:0] bg0, bg1, fg0, fg1, ob0, ob1;
wire [5:0] tx0, tx1;
wire       dl = v[0];              // the shown buffer
sdpram lb_bg0 (.clk(clk), .we(map_we & ~layer & ~wb), .waddr(bx[7:0]), .d({tcol, pen}), .raddr(x), .q(bg0));
sdpram lb_bg1 (.clk(clk), .we(map_we & ~layer &  wb), .waddr(bx[7:0]), .d({tcol, pen}), .raddr(x), .q(bg1));
sdpram lb_fg0 (.clk(clk), .we(map_we &  layer & ~wb), .waddr(bx[7:0]), .d({tcol, pen}), .raddr(x), .q(fg0));
sdpram lb_fg1 (.clk(clk), .we(map_we &  layer &  wb), .waddr(bx[7:0]), .d({tcol, pen}), .raddr(x), .q(fg1));
sdpram #(8, 6) lb_tx0 (.clk(clk), .we(td & ~wb), .waddr(tx[7:0]), .d(txt_px), .raddr(x), .q(tx0));
sdpram #(8, 6) lb_tx1 (.clk(clk), .we(td &  wb), .waddr(tx[7:0]), .d(txt_px), .raddr(x), .q(tx1));
// The sprite buffer is emptied behind the beam
wire clr = ce_pix & ~h[8];
sdpram lb_ob0 (.clk(clk), .we(wb ? clr : obj_px_we), .waddr(wb ? x : obx[7:0]), .d(wb ? 8'd0 : {ocol2, open}), .raddr(x), .q(ob0));
sdpram lb_ob1 (.clk(clk), .we(wb ? obj_px_we : clr), .waddr(wb ? obx[7:0] : x), .d(wb ? {ocol2, open} : 8'd0), .raddr(x), .q(ob1));

////////////////////   COLOURS   ////////////////////

wire       prom_wr = rom_wr && (rom_addr[20:10] == 11'b1_0001_0100_00);   // 114000
wire [6:0] tq, bq, fq, oq;
sdpram #(8, 7) clut_tx (.clk(clk), .we(prom_wr && rom_addr[9:8] == 0), .waddr(rom_addr[7:0]), .d(rom_data[6:0]), .raddr({2'b00, dl ? tx1 : tx0}), .q(tq));
sdpram #(8, 7) clut_bg (.clk(clk), .we(prom_wr && rom_addr[9:8] == 1), .waddr(rom_addr[7:0]), .d(rom_data[6:0]), .raddr(dl ? bg1 : bg0), .q(bq));
sdpram #(8, 7) clut_fg (.clk(clk), .we(prom_wr && rom_addr[9:8] == 2), .waddr(rom_addr[7:0]), .d(rom_data[6:0]), .raddr(dl ? fg1 : fg0), .q(fq));
sdpram #(8, 7) clut_ob (.clk(clk), .we(prom_wr && rom_addr[9:8] == 3), .waddr(rom_addr[7:0]), .d(rom_data[6:0]), .raddr(dl ? ob1 : ob0), .q(oq));

reg [7:0] pal_a;                   // bit 6 of the PROM: transparent
always @* begin
	if      ( c[3] & ~tq[6]) pal_a = {2'b11, tq[5:0]};
	else if ( c[0] & ~oq[6]) pal_a = {2'b01, oq[5:0]};
	else if (~c[1] & ~fq[6]) pal_a = {2'b00, fq[5:0]};
	else if (~c[2] & ~bq[6]) pal_a = {2'b10, bq[5:0]};
	else                     pal_a = 8'h80;
end
wire [7:0] pal_b, ext_b;

wire [7:0] txt_b_now, pal_b_now, ext_b_now;
dpram #(11) txtram (.clk(clk), .we_a(txt_we), .addr_a(a[10:0]), .d_a(din), .q_a(txt_q), .addr_b(txt_rd), .q_b(txt_b_now));
dpram #(8)  palram (.clk(clk), .we_a(pal_we), .addr_a(a[7:0]), .d_a(din), .q_a(pal_q), .addr_b(pal_a), .q_b(pal_b_now));
dpram #(8)  extram (.clk(clk), .we_a(ext_we), .addr_a(a[7:0]), .d_a(din), .q_a(ext_q), .addr_b(pal_a), .q_b(ext_b_now));
dpram #(9)  objram (.clk(clk), .we_a(obj_we), .addr_a(a[8:0]), .d_a(din), .q_a(obj_q), .addr_b(cp[8:0]), .q_b(obj_b));
`ifdef MAME_RULES
reg [7:0] txt_s [0:2047], pal_s [0:255], ext_s [0:255]; reg [7:0] txt_sq, pal_sq, ext_sq;
always @(posedge clk) begin
	if (snap) begin
		for (int i = 0; i < 2048; i++) txt_s[i] <= txtram.mem[i];
		for (int i = 0; i < 256; i++) begin pal_s[i] <= palram.mem[i]; ext_s[i] <= extram.mem[i]; end
	end
	txt_sq <= txt_s[txt_rd]; pal_sq <= pal_s[pal_a]; ext_sq <= ext_s[pal_a];
end
assign {txt_b, pal_b, ext_b} = {txt_sq, pal_sq, ext_sq};
`else
assign {txt_b, pal_b, ext_b} = {txt_b_now, pal_b_now, ext_b_now};
`endif

always @(posedge clk) if (ce_pix) rgb <= {pal_b, ext_b[3:0]};     // green, red, blue as stored: gggg rrrr, bbbb

endmodule
