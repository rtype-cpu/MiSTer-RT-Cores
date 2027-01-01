//============================================================================
//  Commando (Sega): tiles, objects and bullets
//
//  Follows the schematic of the board. While the picture is shown (h 0-255)
//  the video memory gives one tile for every 8 dots: 28 columns of the picture
//  and 4 of the fixed strip. In the 128 dots after it come 8 groups of 16 dots,
//  each with one object of 16 x 16 dots and two bullets of 4 x 4. They are
//  written into line memories of 4 and 2 bits, where the first one stays.
//  "Q" of a line memory is shown and cleared in the next line.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Where objects or bullets overlap the first one in the line memory stays, from the Loco-
// Motion schematic; this differs from MAME, which keeps the highest number.
//
// The last two objects of a line sit one line higher, from the Loco-Motion schematic; this
// differs from MAME.
module video
(
	input             clk,
	input             ce_pix,
	input             as_mame,        // simulation: places and order of the objects as in MAME
	input       [8:0] h,
	input       [8:0] v,
	input             vbl,
	input             flip,
	input             turn180,        // added: the picture upside down, one line later through a line memory

	output     [10:0] vram_a,
	input       [7:0] code_q,         // 8000-87ff
	input       [7:0] attr_q,         // 8800-8fff
	output      [3:0] shape_a,
	input       [3:0] shape_q,        // a000-a00f

	output     [12:0] gfx_a,
	input       [7:0] gfx_q,

	input             prom_wr,        // 000 dots, 100 colours of the tiles
	input       [8:0] prom_addr,
	input       [3:0] prom_data,

	output      [4:0] color           // one dot after "h"
);

////////////////////   PLACE IN THE LINE   ////////////////////

wire       ld      = (h[1:0] == 2'd3);
wire       objects = h[8];                                    // HBLANK
wire       tiles   = (h >= 9'd4) && (h < 9'd260);             // COLMPX
wire       show    = (h >= 9'd8) && (h < 9'd264);             // VPL

// PROM 7A: order of the columns and objects
wire [2:0] col = flip ? ~h[7:5] : h[7:5];
wire       strip = &col;
wire [2:0] column = strip ? 3'd1 : col;
reg  [2:0] group;                                             // objects 0-1, 10-15
wire [1:0] slot = h[6:5] + {1'b0, flip};                      // 0,5,6,7 or 5,6,7,0
always @* case (slot)
	2'd0: group = 3'd0;
	2'd1: group = 3'd5;
	2'd2: group = 3'd6;
	2'd3: group = 3'd7;
endcase

wire [7:0] vr = turn180 ? 8'd254 - v[7:0] : v[7:0];           // line that is worked out
wire [7:0] vt = vr ^ {8{flip}};
assign vram_a  = objects ? {5'd0, h[3], group, h[4], h[2]} : {~strip, vt[7:3], column, h[4:3] ^ {2{flip}}};
assign shape_a = vram_a[3:0];

////////////////////   LINE OF AN OBJECT   ////////////////////

// MAME: all objects one line lower than those of the last group, all bullets as those of the last group
wire       last = (h >= 9'd352);
wire [7:0] vo   = turn180 ? vr - {6'd0, ~last, 1'b0} : !as_mame ? v[7:0] : h[3] ? v[7:0] + {7'd0, ~last} : v[7:0] - {7'd0, last};
wire [7:0] sum  = vo + attr_q;
wire       hit  = &sum[7:4];

////////////////////   REGISTERS   ////////////////////

reg  [7:0] code, t_attr;
reg  [2:0] t_v;
reg        t_4h;
reg  [3:0] vp;
reg        vpos = 0;
reg  [5:0] pal;
reg        from3 = 0;                 // CG: the shift register gives bit 3 first
reg        line_en = 0;
reg  [3:0] sh0, sh1;
reg  [8:0] la, ba;                    // line memory addresses, objects and bullets
reg        b_en = 0;
reg  [2:0] b_shape;
reg  [1:0] b_row;
reg        la_over = 0, ba_over = 0;  // for as_mame

wire       turn = tiles ? t_attr[7] : code[1];
wire       a3   = (tiles ? t_4h : h[2]) ^ turn ^ tiles;
wire       h8d  = h[3] ^ ~h[2];       // 8H, 4 dots later
assign gfx_a = tiles ? {code[7], t_attr[6], code[6:0], a3, t_v ^ {3{turn}}}
                     : {code[7], code[0], code[6:2], vp[3] ^ turn, h8d ^ turn, a3, vp[2:0] ^ {3{turn}}};

always @(posedge clk) if (ce_pix) begin
	if (from3) begin sh0 <= {sh0[2:0], 1'b0}; sh1 <= {sh1[2:0], 1'b0}; end
	else       begin sh0 <= {1'b0, sh0[3:1]}; sh1 <= {1'b0, sh1[3:1]}; end
	la <= la + 1'd1;
	ba <= ba + 1'd1;
	if (&la) la_over <= 1;
	if (&ba) ba_over <= 1;
	if (ld) begin
		{sh1, sh0} <= gfx_q;
		t_attr <= attr_q;
		t_v    <= vt[2:0];
		t_4h   <= h[2] ^ flip;
		b_en   <= tiles | (h[3] & hit & (&sum[3:2]));
		b_shape <= ~shape_q[2:0];
		b_row  <= sum[1:0];
		// PROM 10A
		if (!objects || h[3:2] == 2'd0) code <= code_q;
		if (objects && h[3:2] == 2'd0) begin vp <= sum[3:0]; vpos <= hit; end
		if (objects ? h[3:2] == 2'd1 : h != 9'd3) begin
			pal     <= tiles ? t_attr[5:0] : attr_q[5:0];
			from3   <= tiles ? ~(turn ^ flip) : ~turn;
			line_en <= tiles | vpos;
		end
		if (h == 9'd259) begin pal <= t_attr[5:0]; from3 <= ~(turn ^ flip); line_en <= 1; end
		if (objects && h[3:2] == 2'd1) begin la <= {attr_q[7], code_q}; la_over <= 0; end
		if (objects && h[3])           begin ba <= {~shape_q[3], code_q}; ba_over <= 0; end
		if (h == 9'd7) begin la <= 0; ba <= 0; la_over <= 0; ba_over <= 0; end
	end
end

////////////////////   COLOURS   ////////////////////

reg [3:0] prom[0:511];                // dots 10G and tile colours 9D
reg [1:0] dot;
reg [3:0] cg;
always @(posedge clk) begin
	if (prom_wr) prom[prom_addr] <= prom_data;
	dot <= prom[{3'd0, b_shape, b_row, h[1:0]}][1:0];
end
always @(posedge clk) cg <= prom[{1'b1, pal, from3 ? {sh0[3], sh1[3]} : {sh0[0], sh1[0]}}];

wire [3:0] lq;                        // object of the line memory
wire [1:0] bq;                        // bullet, inverted, 0 is none
wire       any  = |lq;
wire       vid1 = |bq;
wire       from_tile = ~(any & ~(pal[5] & show));

// as_mame: nothing comes back at the left edge, and a later bullet covers an earlier one
wire       obj_wr = line_en & ~(as_mame & la_over & ~show);
wire       bul_wr = b_en    & ~(as_mame & ba_over & ~show);
reg        first_b = 0;
always @(posedge clk) if (ce_pix && ld) first_b <= last & flip;

wire [3:0] lw = show ? 4'd0 : from_tile ? cg : lq;
wire [1:0] bw = show ? 2'd0 : (vid1 & ~(as_mame & ~first_b & (dot != 2'd3))) ? bq : ~dot;

dpram #(9, 4) line_obj (.clk(clk), .a_addr(la), .a_din(lw), .a_we(ce_pix & obj_wr), .a_dout(lq), .b_addr(9'd0), .b_dout());
dpram #(9, 2) line_bul (.clk(clk), .a_addr(ba), .a_din(bw), .a_we(ce_pix & bul_wr), .a_dout(bq), .b_addr(9'd0), .b_dout());

reg  [4:0] straight;
always @(posedge clk) if (ce_pix) begin
	if (!show | (vbl & ~turn180)) straight <= {vid1, 4'd0};
	else if (from_tile)           straight <= {vid1, cg[3:2], vid1 ? ~bq : cg[1:0]};
	else                          straight <= {vid1, lq};
end

////////////////////   UPSIDE DOWN   ////////////////////

wire [7:0] x = h[7:0] - 8'd9;
wire       in_line = (h >= 9'd9) && (h < 9'd265);
wire [4:0] turned;
dpram #(9, 5) line_turn (.clk(clk), .a_addr({v[0], x}), .a_din(straight), .a_we(ce_pix & in_line), .a_dout(), .b_addr({~v[0], ~x}), .b_dout(turned));
assign color = !turn180 ? straight : in_line ? turned : 5'd0;

endmodule
