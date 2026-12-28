//============================================================================
//  Ping-Pong King picture
//
//  Background: 32 x 64 tiles, 8 colours, each strip of 2 columns has its own
//  vertical scroll. Sprites: 64 of 16 x 16 or 32 x 32. Text: 32 x 64 tiles of
//  one bit, scrolls; a set bit takes the colour from the other half of the
//  palette, so it tints what is below it. 1024 colours of 15 bits.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video #(parameter AS_MAME = 0)
(
	input             clk,
	input             ce_pix,
	input             line_end,
	input             act,           // not in the horizontal blanking
	input       [7:0] x,             // changes with ce_pix
	input       [7:0] y,
	input             flip,
	input             spr_buf,

	// processor
	input      [11:0] a,
	input       [7:0] din,
	input       [2:0] spr_we,        // c000, c400, c800
	input             scr_we,        // cc00-cc0f
	input             fgs_we,        // ce00
	input             att_we,        // cf00
	input       [1:0] pal_we,        // d000, d400
	input             vid_we,        // d800
	input             col_we,        // e000
	input             txt_we,        // e800
	output      [7:0] spr_q0, spr_q1, spr_q2,
	output      [7:0] pal_q0, pal_q1,
	output      [7:0] vid_q, col_q, txt_q,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	output reg [14:0] rgb            // three ce_pix after x and y
);

////////////////////   REGISTERS   ////////////////////

reg [7:0] scroll[0:15];
reg [7:0] fg_scroll = 0;
reg [1:0] fg_bank = 0;
always @(posedge clk) begin
	if (scr_we) scroll[a[3:0]] <= din;
	if (fgs_we) fg_scroll <= din;
	if (att_we) fg_bank <= din[1:0];
end

////////////////////   TILES   ////////////////////

reg [7:0] px, px1;
reg       act0, act1;
reg [8:0] by, fy;
wire [7:0] fx = x ^ {8{flip}}, fyy = y ^ {8{flip}};
always @(posedge clk) if (ce_pix) begin
	px <= fx; act0 <= act;
	by <= {1'b0, fyy} - {1'b0, scroll[fx[7:4]]} + 9'h100;
	fy <= {1'b0, fyy} + {fg_scroll[7], fg_scroll};
end

wire [7:0] vid_t, col_t, txt_t;
dpram #(11) vid_ram (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(vid_we), .a_dout(vid_q), .b_addr({by[8:3], px[7:3]}), .b_dout(vid_t));
dpram #(11) col_ram (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(col_we), .a_dout(col_q), .b_addr({by[8:3], px[7:3]}), .b_dout(col_t));
dpram #(11) txt_ram (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(txt_we), .a_dout(txt_q), .b_addr({fy[8:3], px[7:3]}), .b_dout(txt_t));

wire [7:0] tx_d, b3_d, b12_d;
wire [9:0] code = {col_t[1:0], vid_t};
rom #(13) tx_rom  (.clk(clk), .we(rom_wr && rom_addr[17:13] == 5'h0A), .waddr(rom_addr[12:0]), .din(rom_data), .addr({fg_bank, txt_t, fy[2:0]}), .dout(tx_d));
rom #(13) b3_rom  (.clk(clk), .we(rom_wr && rom_addr[17:13] == 5'h0B), .waddr(rom_addr[12:0]), .din(rom_data), .addr({code[8:0], px[2], by[2:0]}), .dout(b3_d));
rom #(14) b12_rom (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h6),  .waddr(rom_addr[13:0]), .din(rom_data), .addr({code, px[2], by[2:0]}), .dout(b12_d));

wire [1:0] bit4 = ~px[1:0];
reg  [7:0] bg_c;                     // colour and pixel, one ce_pix later
reg        fg_c;
always @(posedge clk) if (ce_pix) begin
	px1  <= px; act1 <= act0;
	bg_c <= {~col_t[7:3], b3_d[{code[9], bit4}], b12_d[{1'b1, bit4}], b12_d[{1'b0, bit4}]};
	fg_c <= tx_d[~px[2:0]];
end

////////////////////   SPRITES   ////////////////////

// The sprites of a line are drawn into a line memory during the line before it.
reg        side = 0;                 // memory that is drawn into
reg  [7:0] line = 0;
reg  [2:0] st = 0;
reg  [6:0] n = 0;                    // sprite and which of its two bytes
wire [9:0] sa = {2'b00, spr_buf, n};
wire [7:0] s0, s1, s2;
dpram #(10) spr_ram0 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(spr_we[0]), .a_dout(spr_q0), .b_addr(sa), .b_dout(s0));
dpram #(10) spr_ram1 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(spr_we[1]), .a_dout(spr_q1), .b_addr(sa), .b_dout(s1));
dpram #(10) spr_ram2 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(spr_we[2]), .a_dout(spr_q2), .b_addr(sa), .b_dout(s2));

// Place of the sprites. With the flip switch the program turns the places around
// so that x + x' = 350 and y + y' = 242 for a small sprite. That only fits the
// turned background if sprites start at 55 and 241. MAME has 56 and 240.
localparam signed [10:0] LEFT = AS_MAME ? 11'sd56 : 11'sd55;
localparam         [7:0] TOP  = AS_MAME ? 8'd240  : 8'd241;

reg  [7:0] num, ypos;
reg  [4:0] att, scol;
reg signed [10:0] sx;
reg  [4:0] row, i;
wire       big = att[4];
wire       xf = att[2] ^ flip, yf = att[3] ^ flip;
wire [7:0] dy = line - (TOP - ypos - (big ? 8'd16 : 8'd0));
wire       hit = big ? (dy < 8'd32) : (dy < 8'd16);

// pixel i of the row: quarter of a big sprite, then the place in it
wire       qx = big & (i[4] ^ xf), qy = big & (row[4] ^ yf);
wire [3:0] ix = i[3:0] ^ {4{xf}}, iy = row[3:0] ^ {4{yf}};
wire [8:0] tile = {att[1] ^ att[0], num} + {qy, qx};       // banks 0, 1, 1, 2; there are only two
wire [5:0] off = {iy[3], ix[3:2], iy[2:0]};
wire [7:0] s3_d, s12_d;
rom #(14) s3_rom  (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h7), .waddr(rom_addr[13:0]), .din(rom_data), .addr({tile[8], tile[6:0], off}), .dout(s3_d));
rom #(15) s12_rom (.clk(clk), .we(rom_wr && rom_addr[17:15] == 3'h4), .waddr(rom_addr[14:0]), .din(rom_data), .addr({tile, off}), .dout(s12_d));

reg        d_we = 0, d_hi, d_none;
reg  [1:0] d_bit;
reg  [7:0] d_x;
wire signed [10:0] dx = sx + $signed({6'd0, i});
wire [2:0] d_pix = {s3_d[{d_hi, d_bit}], d_none ? 2'b00 : {s12_d[{1'b1, d_bit}], s12_d[{1'b0, d_bit}]}};

always @(posedge clk) begin
	d_we <= 0;
	case (st)
		3'd1: st <= 3'd2;                                       // first byte is read
		3'd2: begin num <= s0; ypos <= s1; att <= s2[4:0]; n[0] <= 1; st <= 3'd3; end
		3'd3: st <= 3'd4;
		3'd4: begin
			scol <= s0[4:0]; sx <= $signed({2'b00, s2[0], s1}) - LEFT; row <= dy[4:0]; i <= 0;
			if (hit) st <= 3'd5;
			else begin n <= n + 1'd1; st <= (&n[6:1]) ? 3'd0 : 3'd1; end
		end
		3'd5: begin
			d_we <= (dx >= 0) && (dx < 11'sd256); d_x <= dx[7:0];
			d_hi <= tile[7]; d_none <= &tile[8:7]; d_bit <= ~ix[1:0];
			i <= i + 1'd1;
			if (i == (big ? 5'd31 : 5'd15)) begin n <= n + 1'd1; st <= (&n[6:1]) ? 3'd0 : 3'd1; end
		end
		default: ;
	endcase
	if (line_end) begin side <= ~side; line <= y + 8'd2; n <= 0; st <= 3'd1; end
end

wire [7:0] l0_q, l1_q;
wire [7:0] l_d = {scol, d_pix};
reg        clr = 0;                  // each pixel is cleared after it was shown
reg  [7:0] sp_c;
reg  [2:0] step = 0;
always @(posedge clk) begin
	step <= ce_pix ? 3'd0 : (&step ? step : step + 1'd1);
	clr  <= (step == 3'd4) & act1;
	if (step == 3'd2) sp_c <= side ? l0_q : l1_q;
end
wire [7:0] show = px1 ^ {8{flip}};   // sprites are placed by the program, also when the picture is turned
wire       put = d_we & (d_pix != 0);
rom2 #(8, 8) line0 (.clk(clk), .addr(side ? show : d_x), .din(side ? 8'd0 : l_d), .we(side ? clr : put), .dout(l0_q));
rom2 #(8, 8) line1 (.clk(clk), .addr(side ? d_x : show), .din(side ? l_d : 8'd0), .we(side ? put : clr), .dout(l1_q));

////////////////////   COLOUR   ////////////////////

reg  [9:0] color;
always @(posedge clk) color <= (sp_c[2:0] != 0) ? {fg_c, 1'b1, sp_c} : {fg_c, 1'b0, bg_c};
wire [7:0] lo, hi;
dpram #(10) pal_ram0 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(pal_we[0]), .a_dout(pal_q0), .b_addr(color), .b_dout(lo));
dpram #(10) pal_ram1 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(pal_we[1]), .a_dout(pal_q1), .b_addr(color), .b_dout(hi));
always @(posedge clk) if (ce_pix) rgb <= {lo[3:0], hi[4], lo[7:4], hi[5], hi[3:0], hi[6]};

endmodule

// one port memory
module rom2 #(parameter AW = 8, DW = 8)
(
	input               clk,
	input      [AW-1:0] addr,
	input      [DW-1:0] din,
	input               we,
	output reg [DW-1:0] dout
);
reg [DW-1:0] mem[0:(1<<AW)-1];
always @(posedge clk) begin
	if (we) mem[addr] <= din;
	dout <= mem[addr];
end
endmodule
