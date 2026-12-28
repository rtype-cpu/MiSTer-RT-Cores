//============================================================================
//  Lady Frog video: one 32 x 32 tile layer, each column scrolls by itself,
//  and up to 32 sprites of 16 x 16 pixels on top. 4 bits per pixel.
//
//  Everything is named the way the monitor scans. The player sees the picture
//  turned by 90 degrees.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input       [8:0] h,
	input       [8:0] v,
	input             line_end,

	input             flip_x,
	input             flip_y,      // the game's normal picture has this one set
	input       [1:0] tile_bank,
	input             spr_high,    // sprites in the third pair of picture ROMs

	// processor
	input      [10:0] a,
	input       [7:0] din,
	input             vram_we,     // c000-c7ff, again at c800
	input             obj_we,      // dc00-dcff
	output      [7:0] vram_q,
	output      [7:0] obj_q,

	// picture ROMs
	output reg        gfx_rd = 0,
	output reg [16:0] gfx_addr,    // tile, line
	input      [31:0] gfx_q,
	input             gfx_ok,

	output reg  [8:0] color        // palette address, one pixel after h
);

////////////////////   MEMORY   ////////////////////

wire [7:0] vf = v[7:0] ^ {8{flip_y}};

reg [10:0] vb_addr;
wire [7:0] vb;
dpram #(11) vram (.clk(clk), .a_addr(a), .a_din(din), .a_we(vram_we), .a_dout(vram_q), .b_addr(vb_addr), .b_dout(vb));

reg  [7:0] ob_addr;
wire [7:0] obj;
dpram #(8) obj_ram (.clk(clk), .a_addr(a[7:0]), .a_din(din), .a_we(obj_we), .a_dout(obj_q), .b_addr(ob_addr), .b_dout(obj));

// second copy of the scroll values (dca0-dcbf), so that tiles and sprites can be read together
reg  [4:0] col;
wire [7:0] scroll;
rom #(5) scroll_ram (.clk(clk), .we(obj_we & (a[7:5] == 3'b101)), .waddr(a[4:0]), .din(din), .addr(col), .dout(scroll));

////////////////////   PICTURE ROM ACCESS   ////////////////////

// Tiles go first, sprites use the time between. A word that comes for an address
// that is no longer wanted is not used.
reg         tile_rq = 0, spr_rq = 0, spr_own = 0;
reg  [16:0] tile_a, spr_a;
wire        tile_ok = gfx_ok & ~spr_own & (gfx_addr == tile_a);
wire        spr_ok  = gfx_ok & spr_own & (gfx_addr == spr_a);
always @(posedge clk) begin
	if (gfx_ok) gfx_rd <= 0;
	else if (!gfx_rd) begin
		if (tile_rq)     begin gfx_rd <= 1; spr_own <= 0; gfx_addr <= tile_a; end
		else if (spr_rq) begin gfx_rd <= 1; spr_own <= 1; gfx_addr <= spr_a; end
	end
end

// Four planes, two in each ROM of a pair, stored inverted
function [3:0] pixel(input [31:0] q, input [2:0] x);
	reg [15:0] w;
	begin
		w = x[2] ? q[31:16] : q[15:0];
		pixel = ~{w[{2'b11, x[1:0]}], w[{2'b10, x[1:0]}], w[{2'b01, x[1:0]}], w[{2'b00, x[1:0]}]};
	end
endfunction

////////////////////   TILES   ////////////////////

// Column n + 1 is fetched while column n is shown, column 0 at the end of the line before
wire       pre  = ce_pix && (h == 9'd359);
wire       next = line_end || (ce_pix && !h[8] && h[2:0] == 3'd7);
wire [4:0] ncol = pre ? 5'd0 : line_end ? 5'd1 : h[7:3] + 5'd2;

reg  [2:0] ts = 3'd7;
reg  [7:0] ty;
reg  [7:0] code;
reg [31:0] t_new, t_now;
reg  [3:0] t_pal, t_pal_now;
reg  [7:0] vline;

always @(posedge clk) begin
	if (tile_ok) begin t_new <= gfx_q; tile_rq <= 0; end
	case (ts)
		3'd0: ts <= 3'd1;
		3'd1: begin ty <= vline - 8'd15 + scroll; ts <= 3'd2; end
		3'd2: begin vb_addr <= 11'h080 + {ty[7:3], col, 1'b0}; ts <= 3'd3; end
		3'd3: begin vb_addr[0] <= 1'b1; ts <= 3'd4; end
		3'd4: begin code <= vb; ts <= 3'd5; end
		3'd5: begin
			t_pal   <= vb[3:0];
			tile_a  <= {tile_bank, vb[5:4], vb[7:6], code, ~ty[2:0]};
			tile_rq <= 1;
			ts      <= 3'd7;
		end
		default: ;
	endcase
	if (pre | next) begin
		col   <= ncol ^ {5{flip_x}};
		vline <= pre ? (v == 9'd261 ? 8'd0 : v[7:0] + 8'd1) ^ {8{flip_y}} : (line_end ? (v == 9'd261 ? 8'd0 : v[7:0] + 8'd1) : v[7:0]) ^ {8{flip_y}};
		ts    <= 0;
	end
	if (next) begin t_now <= t_new; t_pal_now <= t_pal; end
end

wire [3:0] tile_px = pixel(t_now, h[2:0] ^ {3{flip_x}});

////////////////////   SPRITES   ////////////////////

// While a line is shown, the next one is put together in the other half of the
// line buffer. The half that was shown is cleared behind the beam. The 32
// bytes at dc80 say which sprite comes when, the first of them is on top.
//
// 0: line   1: flip Y, flip X, -, picture bit 8, colour   2: picture   3: column
reg  [7:0] line;                   // the line that is being put together
reg        half = 0;               // the half that is shown
reg  [5:0] n = 6'd32;
reg  [3:0] st = 4'd15;
reg  [8:0] dy;                     // line in the sprite; with 9 bits, so FF does not come back at the other edge
reg  [7:0] attr, pic, sx;
reg        side;                   // left or right half of the sprite
reg [31:0] s_q;
reg  [3:0] px = 4'd8;              // pixel being written, 8 = none
reg  [7:0] w_x;
reg  [2:0] w_fx;
reg  [3:0] w_pal;
reg [31:0] w_q;

wire [3:0] row = dy[3:0] ^ {4{attr[7]}};
wire       fx  = attr[6];

always @(posedge clk) begin
	if (px != 4'd8) px <= px + 1'd1;
	case (st)
		4'd0: begin                                       // sprite number
			if (n[5]) st <= 4'd15;
			else begin ob_addr <= 8'h9F - {3'd0, n[4:0]}; st <= 4'd1; end
		end
		4'd1: st <= 4'd2;
		4'd2: begin ob_addr <= {1'b0, obj[4:0], 2'd0}; st <= 4'd3; end
		4'd3: begin ob_addr[1:0] <= 2'd1; st <= 4'd4; end
		4'd4: begin dy <= {1'b0, line} + obj - 9'd238; ob_addr[1:0] <= 2'd2; st <= 4'd5; end
		4'd5: begin attr <= obj; ob_addr[1:0] <= 2'd3; st <= 4'd6; end
		4'd6: begin
			pic <= obj;
			if (dy[8:4] != 0) begin n <= n + 1'd1; st <= 4'd0; end
			else st <= 4'd7;
		end
		4'd7: begin sx <= obj; side <= 0; st <= 4'd8; end
		4'd8: begin
			spr_a  <= {spr_high, 2'b00, attr[4], pic, row[3], side ^ fx, row[2:0]};
			spr_rq <= 1; st <= 4'd9;
		end
		4'd9: if (spr_ok) begin s_q <= gfx_q; spr_rq <= 0; st <= 4'd10; end
		4'd10: if (px == 4'd8) begin                      // the half before is written
			px <= 0; w_x <= sx + {4'd0, side, 3'd0}; w_fx <= {3{fx}}; w_pal <= attr[3:0]; w_q <= s_q;
			side <= 1;
			if (side) begin n <= n + 1'd1; st <= 4'd0; end else st <= 4'd8;
		end
		default: ;
	endcase
	if (line_end) begin
		half <= ~half;
		// line v + 1 starts now, v + 2 is put together
		line <= ((v == 9'd260) ? 8'd0 : (v == 9'd261) ? 8'd1 : v[7:0] + 8'd2) ^ {8{flip_y}};
		n <= 0; st <= 0; spr_rq <= 0;
	end
end

wire [3:0] spr_px = pixel(w_q, px[2:0] ^ w_fx);
wire       draw   = (px != 4'd8) && (spr_px != 4'd15);     // colour 15 is not drawn
wire [7:0] draw_x = (w_x + px[2:0]) ^ {8{flip_x}};

reg  [7:0] lb0[0:255];
reg  [7:0] lb1[0:255];
reg  [7:0] lb0_q, lb1_q;
wire       clear = ce_pix & ~h[8];
wire [7:0] a0 = half ? draw_x : h[7:0];
wire [7:0] a1 = half ? h[7:0] : draw_x;
wire [7:0] d0 = half ? {w_pal, spr_px} : 8'hFF;
wire [7:0] d1 = half ? 8'hFF : {w_pal, spr_px};
always @(posedge clk) begin
	if (half ? draw : clear) lb0[a0] <= d0;
	lb0_q <= lb0[a0];
end
always @(posedge clk) begin
	if (half ? clear : draw) lb1[a1] <= d1;
	lb1_q <= lb1[a1];
end
wire [7:0] spr = half ? lb1_q : lb0_q;

always @(posedge clk) if (ce_pix) color <= (spr[3:0] != 4'd15) ? {1'b1, spr} : {1'b0, t_pal_now, tile_px};

endmodule
