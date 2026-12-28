// Picture: background (tiles drawn from RAM), text, 32 sprites.
//
// Each line is put together in a line buffer while the line before it is on
// the screen: background, then text, then the sprites in rising order, so a
// later write covers an earlier one.
module video
(
	input             clk,
	input             ce_pix,
	input       [8:0] h,
	input       [8:0] v,
	input             flip,         // the game's own flip
	input             turn,         // extra half turn of the whole picture
	input       [7:0] ctl0,         // E402: b0-2 scroll, b3 picture on
	input       [7:0] ctl1,         // E403: scroll
	input       [7:0] ctl2,         // E404: scroll along the line count

	output reg [13:0] bg_a,
	input       [7:0] bg_q,
	output reg [10:0] tx_a,
	input       [7:0] tx_q,
	output reg  [6:0] sp_a,
	input       [7:0] sp0_q,
	input       [7:0] sp1_q,
	output reg [13:0] chr_a,
	input       [7:0] chr_q,
	output reg [15:0] spr_a,
	input       [7:0] spr_q0,       // low plane
	input       [7:0] spr_q1,
	input       [7:0] spr_q2,

	output      [4:0] pen           // one pixel clock behind h
);

// ---- line buffer, double
reg        wr;
reg  [7:0] wx;
reg  [4:0] wd;
reg        side = 0;               // half being drawn
wire [4:0] lb_q;
dpram #(9,5) lb
(
	.clk(clk), .a_addr({side, wx}), .a_d(wd), .a_we(wr), .a_q(),
	.b_addr({~side, h[7:0] ^ {8{turn}}}), .b_q(lb_q)
);
reg [4:0] pen_r;
always @(posedge clk) if(ce_pix) pen_r <= ctl0[3] ? lb_q : 5'h10;
assign pen = pen_r;

// ---- the line to draw
wire [7:0] lnext = (v[7:0] + 8'd2) ^ {8{flip ^ turn}};
reg  [7:0] ly;                      // line in the game's own coordinates
reg        fl;
wire       start = ce_pix && h == 9'd383;

// ---- scroll
// With the picture turned the background sits 4 pixels further. The program makes up for it
// in the pitching event (table at 6555: FE for player 1, FA for player 2), where the picture
// has to stop at a tile's edge. MAME leaves it out and shows slices of wrong tiles there.
`ifdef MAME_FLIP
localparam [9:0] FLIP_BG = 10'd0;
`else
localparam [9:0] FLIP_BG = 10'd4;
`endif
wire [9:0] scr = {2'b00, ctl1} + {1'b0, ctl0[0], 8'd0} + {ctl0[2], 9'd0}
               - (ctl0[1] ? 10'd0 : 10'h100) + (ctl1 == 0 ? 10'h100 : 10'd0) + 10'd2
               + (flip ? FLIP_BG : 10'd0);

localparam S_IDLE = 0, S_BG = 1, S_TX = 2, S_SPH = 3, S_SPD = 4;
reg  [2:0] st = S_IDLE;
reg  [3:0] c;                       // step inside one item
reg  [6:0] n;                       // item
reg  [9:0] sc;
reg  [7:0] sy;                      // background line

// background: item n is 4 pixels, first pixel at n*4 - sc[1:0]
wire [9:0] bx   = {1'b0, n, 2'b00} + {sc[9:2], 2'b00};
wire signed [9:0] bpos = $signed({1'b0, n, 2'b00}) - $signed({8'd0, sc[1:0]});
reg  [6:0] tile;
reg  [7:0] b01, b2;
wire [12:0] ga  = {tile, bx[3:2], ~sy[3:0]};
wire [3:0] n2   = ga[10] ? b2[7:4] : b2[3:0];

// text: item n is 8 pixels
wire [4:0] tcol = n[4:0] + (fl ? 5'h1F : 5'h02);
reg  [7:0] tcode, tl;
reg  [2:0] tattr;

// sprites
reg  [7:0] sa, sx;
reg [10:0] code;
reg  [4:0] dy;
wire [8:0] dyc  = {1'b0, ly} - {1'b0, sp0_q};
wire [10:0] cwrap = code >= 11'd1536 ? code - 11'd1536 : code;
wire signed [9:0] spos = $signed({2'b00, sx}) - 10'sd3 + $signed({6'd0, c});
wire [3:0] px   = c ^ {4{sa[3]}};     // pixel of the pattern
reg  [2:0] pxd1, pxd2;
reg signed [9:0] posd1, posd2;
reg        vd1, vd2;
wire [2:0] sbits = {spr_q2[pxd2], spr_q1[pxd2], spr_q0[pxd2]};

// what to write
wire [1:0] bi = c[1:0] + 1'd1;
reg        w;
reg signed [9:0] wpos;
always_comb begin
	w = 0; wpos = 0; wd = 0;
	case(st)
	S_BG: if(c >= 4'd7 && c < 4'd11) begin
		wpos = bpos + $signed({8'd0, bi});
		w    = 1;
		wd   = {2'b10, ~b01[{1'b0, bi}], ~b01[{1'b1, bi}], ~n2[bi]};
	end
	S_TX: if(c[3]) begin
		wpos = $signed({2'b00, n[4:0], c[2:0]});
		wd   = {2'b11, tattr[2], c[2] ? {chr_q[{1'b1, c[1:0]}], chr_q[{1'b0, c[1:0]}]}
		                             : {tl[{1'b1, c[1:0]}], tl[{1'b0, c[1:0]}]}};
		w    = |wd[1:0];
	end
	default: ;
	endcase
	if(vd2) begin
		wpos = posd2;
		wd   = {2'b00, sbits};
		w    = |sbits;
	end
	wr = w && wpos[9:8] == 0;
	wx = wpos[7:0] ^ {8{fl}};
end

always @(posedge clk) begin
	c   <= c + 1'd1;
	vd1 <= 0;
	vd2 <= vd1; pxd2 <= pxd1; posd2 <= posd1;

	case(st)
	S_BG: begin
		case(c)
		0: bg_a <= {4'd0, bx[9:8], ~sy[7], bx[7:4], ~sy[6:4]};
		2: tile <= bg_q[6:0];
		3: bg_a <= {ga[12:10], 1'b1, ga[9:0]};
		4: bg_a <= {ga[12:11], 2'b10, ga[9:0]};
		5: b01  <= bg_q;
		6: b2   <= bg_q;
		default: ;
		endcase
		if(c == 4'd10) begin
			c <= 0; n <= n + 1'd1;
			if(n == 7'd64) begin n <= 0; st <= S_TX; end
		end
	end

	S_TX: begin
		case(c)
		0: tx_a  <= {1'b0, tcol, ~ly[7:3]};
		1: tx_a  <= {1'b1, tcol, ~ly[7:3]};
		2: tcode <= tx_q;
		3: begin tattr <= tx_q[2:0]; chr_a <= {1'b0, tx_q[1:0], tcode, ~ly[2:0]}; end
		4: chr_a[13] <= 1'b1;
		5: tl    <= chr_q;
		default: ;
		endcase
		if(c == 4'd15) begin
			c <= 0; n <= n + 1'd1;
			if(n == 7'd31) begin n <= 0; st <= S_SPH; end
		end
	end

	S_SPH: begin                    // read the four bytes of sprite n
		case(c)
		0: sp_a <= {n[4:0], 2'd0};
		1: sp_a <= {n[4:0], 2'd1};
		2: begin sa <= sp0_q; code[10:8] <= sp1_q[2:0]; sp_a <= {n[4:0], 2'd2}; end
		3: begin code[7:0] <= sp0_q; sp_a <= {n[4:0], 2'd3}; end
		4: begin
			dy <= dyc[4:0];
			if(!sa[0] || dyc[8] || dyc[7:0] >= (sa[4] ? 8'd32 : 8'd16)) begin
				c <= 0; n <= n + 1'd1;
				if(n == 7'd31) st <= S_IDLE;
			end
		end
		5: begin
			sx <= sp0_q;
			if(sa[4] && !dy[4]) code <= code + 1'd1;
			st <= S_SPD; c <= 0;
		end
		default: ;
		endcase
	end

	S_SPD: begin                    // 16 pixels
		spr_a <= {cwrap, px[3], ~dy[3:0]};
		pxd1  <= px[2:0];
		posd1 <= spos;
		vd1   <= 1;
		if(c == 4'd15) begin
			c <= 0; n <= n + 1'd1; st <= S_SPH;
			if(n == 7'd31) st <= S_IDLE;
		end
	end
	default: ;
	endcase

	if(start) begin
		side <= ~side;
		fl   <= flip;
		// the line after the one that starts now
		ly   <= lnext;
		sy   <= lnext - ctl2;
		sc   <= scr;
		n    <= 0; c <= 0; st <= S_BG;
	end
end
endmodule
