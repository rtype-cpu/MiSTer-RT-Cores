//============================================================================
//  Three picture layers, the priority memory and the mixer
//
//  Each layer is 512 x 512 pixels of 8 bits. 512 x 512 bytes of priority memory
//  choose the order of the layers for every pixel. The order and the mixing are
//  MAME's (nobody has compared them with a real board yet):
//    0F  layer 2, 0, 1        CF  colour of layer 0, colour of layer 1, layer 2
//    30  layer 1, 0, 2        else  layer 0, 1, 2
//  Sprites of priority 0 lie below all, 1 above the first layer, 2 above the
//  second, 3 above all.
//
//  Turned picture (switch 2): the scroll values the program then uses fit when
//  the picture chips count down, and when the priority memory counts down from
//  its scroll value.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input              clk,
	input              ce_pix,
	input              line_start,
	input        [9:0] h,
	input        [8:0] line,         // of the picture, 0 to 239
	input              fetch_on,     // the next line is part of the picture
	input        [8:0] next_line,
	input              vis,          // this pixel is shown

	// registers of the three layers, taken over once per picture
	input              take,
	input [2:0] [15:0] scroll_x, scroll_y, bright1, bright2,
	input        [2:0] enable,
	input        [2:0] flip,
	input       [15:0] pri_x, pri_y,
	input              pri_flip,
	input [2:0] [15:0] back,         // colour 100 of each layer

	// colours of the layers, 68000 side
	input        [7:0] pal_a,
	input  [2:0] [1:0] pal_we,
	input       [15:0] pal_d,
	output [2:0][15:0] pal_q,

	// colours of the sprites
	output reg  [13:0] spal_a,
	input       [15:0] spal_q,

	// sprite pixel
	output reg         spr_rd,
	output reg   [8:0] spr_x,
	output reg   [7:0] spr_y,
	input       [15:0] spr_q,

	// picture memory, 8 words at a time
	output reg         rd_req = 0,
	output      [23:0] rd_addr,
	input              rd_ack,
	input              rd_valid,
	input       [15:0] rd_data,
	output reg         late,         // a line was not complete in time

	output reg  [23:0] rgb
);

// ======== registers of this picture ========
reg [2:0] [8:0] sx, sy;
reg [2:0] [7:0] br1, br2;
reg       [2:0] en, fl;
reg       [8:0] px, py;
reg             pf;
always @(posedge clk) if (take) begin
	for (int i = 0; i < 3; i++) begin
		sx[i] <= scroll_x[i][8:0]; sy[i] <= scroll_y[i][8:0]; br1[i] <= bright1[i][7:0]; br2[i] <= bright2[i][7:0];
	end
	en <= enable; fl <= flip; px <= pri_x[8:0]; py <= pri_y[8:0]; pf <= pri_flip;
end

// place of the first pixel, and of a line, in each memory (3 = priority)
wire [3:0] [8:0] x0, y0;
wire       [3:0] dn = {pf, fl};
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : pos
	assign x0[g] = fl[g] ? 9'd444 - sx[g] : sx[g] + 9'd67;            // 444 = -68
	assign y0[g] = fl[g] ? 9'd500 - sy[g] - next_line : sy[g] + 9'd11 + next_line;
end endgenerate
assign x0[3] = pf ? px - 9'd67 : px + 9'd66;
assign y0[3] = pf ? py - 9'd11 - next_line : py + 9'd11 + next_line;

// ======== reading the next line: 21 groups of 16 pixels from each memory ========
reg        bank = 0;                         // buffer being filled
reg  [1:0] fm;                               // memory asked for
reg  [4:0] fg, fn;                           // group, number of groups
reg        fetch = 0;
reg  [8:0] fy;
wire [8:0] lo = dn[fm] ? x0[fm] - 9'd319 : x0[fm];
assign rd_addr = {1'b1, fm[0], 4'd0, fm[1], fy, fg, 3'd0};
reg        begin_mem;

// where the arriving words go: up to 2 requests are under way
reg  [6:0] q_at[0:1];
reg        q_w = 0, q_r = 0;
reg  [2:0] q_n = 0;
reg  [1:0] open = 0;
always @(posedge clk) begin
	late <= 0;
	if (rd_ack) begin rd_req <= 0; q_at[q_w] <= {fm, fg}; q_w <= ~q_w; end
	if (rd_valid) begin q_n <= q_n + 1'd1; if (q_n == 7) q_r <= ~q_r; end
	open <= open + (rd_ack ? 2'd1 : 2'd0) - ((rd_valid && q_n == 7) ? 2'd1 : 2'd0);

	begin_mem <= 0;
	if (begin_mem) begin fy <= y0[fm]; fg <= lo[8:4]; fn <= 0; end
	else if (fetch && !rd_req && !rd_ack && open < 2) rd_req <= 1;
	if (rd_ack) begin
		fg <= fg + 1'd1; fn <= fn + 1'd1;
		if (fn == 5'd20) begin
			if (fm == 3) fetch <= 0; else begin fm <= fm + 1'd1; begin_mem <= 1; end
		end
	end

	if (line_start) begin
		if (fetch || open != 0) late <= 1;
		bank <= ~bank;
		fetch <= 0; rd_req <= rd_req & ~rd_ack;
		if (fetch_on) begin fetch <= 1; fm <= 0; begin_mem <= 1; end
	end
end
wire [1:0] in_m = q_at[q_r][6:5];

// ======== line buffers ========
reg  [3:0] [8:0] cx;
reg        [3:0] odd;
wire [3:0] [15:0] lq;
generate for (g = 0; g < 4; g = g + 1) begin : lines
	ram1r1w #(9, 16) l (.clk(clk), .we(rd_valid && in_m == g), .wa({bank, q_at[q_r][4:0], q_n}), .d(rd_data), .ra({~bank, cx[g][8:1]}), .q(lq[g]));
end endgenerate

// ======== one pixel ========
// clock 1: places are known, 2: line buffers and sprites read, 3: colours, then one mixing step per clock
reg   [5:0] go;
reg         on;
always @(posedge clk) begin
	go <= {go[4:0], ce_pix}; spr_rd <= 0;
	if (ce_pix) begin
		for (int i = 0; i < 4; i++) cx[i] <= dn[i] ? x0[i] - h[8:0] : x0[i] + h[8:0];
		spr_rd <= vis; spr_x <= h[8:0]; spr_y <= line[7:0]; on <= vis;
	end
end

// go[0]: cx valid. go[1]: lq valid. go[3]: sprite pixel valid
reg  [3:0] [7:0] px8;
reg       [15:0] spx;
reg              shown;
always @(posedge clk) begin
	odd <= {cx[3][0], cx[2][0], cx[1][0], cx[0][0]};
	if (go[1]) for (int i = 0; i < 4; i++) px8[i] <= odd[i] ? lq[i][15:8] : lq[i][7:0];
	if (go[3]) begin spal_a <= spr_q[13:0]; spx <= spr_q; shown <= on; end
end

// colours: 256 per layer
wire [2:0] [15:0] cq;
generate for (g = 0; g < 3; g = g + 1) begin : colours
	ram16 #(8) pal (.clk(clk), .a(pal_a), .we(pal_we[g]), .d(pal_d), .q(pal_q[g]), .b(px8[g]), .qb(cq[g]));
end endgenerate

function [23:0] wide(input [15:0] c);            // green, red, blue, 5 bits each -> R G B
	wide = {c[9:5], c[9:7], c[14:10], c[14:12], c[4:0], c[4:2]};
endfunction

// order of the layers
reg  [1:0] n0, n1, n2;                           // layer drawn first, second, third
reg        cf;
always @* begin
	cf = 0; {n0, n1, n2} = {2'd0, 2'd1, 2'd2};
	case (px8[3])
		8'h0F: {n0, n1, n2} = {2'd2, 2'd0, 2'd1};
		8'h30: {n0, n1, n2} = {2'd1, 2'd0, 2'd2};
		8'hCF: cf = 1;
		default: ;
	endcase
end

// what each layer gives
reg [2:0] [23:0] col;
reg [2:0]  [7:0] alpha;
always @(posedge clk) for (int i = 0; i < 3; i++) begin
	col[i]   <= wide((cf && i < 2) ? back[i] : cq[i]);
	alpha[i] <= !en[i] ? 8'd0 : ((cf && i < 2) ? back[i][15] : cq[i][15]) ? br2[i] : br1[i];
end

// mixing: result = (below * (256 - a) + colour * a) / 256, a = FF: colour alone
function [7:0] mix1(input [7:0] d, input [7:0] s, input [7:0] a);
	reg [16:0] t;
	begin t = d * (9'd256 - {1'b0, a}) + s * a; mix1 = t[15:8]; end
endfunction
function [23:0] mix(input [23:0] d, input [23:0] s, input [7:0] a);
	mix = a == 8'hFF ? s : a == 0 ? d : {mix1(d[23:16], s[23:16], a), mix1(d[15:8], s[15:8], a), mix1(d[7:0], s[7:0], a)};
endfunction

// The sprite colour is there with go[5]; the steps run with whatever pixel is in the
// registers, only the last one is taken.
reg [23:0] f0, f1, f2, m_s;
reg  [7:0] a1, a2, m_a;
reg [23:0] l1, l2;
reg [23:0] s1c, s2c, s3c;
reg  [2:0] s1p, s2p, s3p;                        // {on, priority}
reg        v0, v1, v2, h0, h1, h2;

always @(posedge clk) begin
	// go[5]: spal_q valid, col/alpha valid
	v0 <= go[5]; h0 <= shown; h1 <= h0; h2 <= h1;
	if (go[5]) begin
		f0  <= mix((spx[15:14] == 0 && spx[7:0] != 0) ? wide(spal_q) : 24'd0, col[n0], alpha[n0]);
		s1c <= wide(spal_q); s1p <= {spx[7:0] != 0, spx[15:14]};
		l1  <= col[n1]; a1 <= (cf || px8[n1] != 0) ? alpha[n1] : 8'd0;
		l2  <= col[n2]; a2 <= px8[n2] != 0 ? alpha[n2] : 8'd0;
	end
	v1 <= v0;
	if (v0) begin
		f1 <= mix(s1p == 3'b101 ? s1c : f0, l1, a1);
		s2c <= s1c; s2p <= s1p; m_s <= l2; m_a <= a2;
	end
	v2 <= v1;
	if (v1) begin
		f2 <= mix(s2p == 3'b110 ? s2c : f1, m_s, m_a);
		s3c <= s2c; s3p <= s2p;
	end
	if (v2) rgb <= !h2 ? 24'd0 : s3p == 3'b111 ? s3c : f2;
end

endmodule
