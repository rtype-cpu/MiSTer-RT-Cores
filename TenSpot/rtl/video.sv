//============================================================================
//  Galaxian picture: 32 columns of characters that scroll one by one, 8 objects,
//  8 shots and the star field.
//
//  x is 0-383 (picture 0-255), y is 0-263 (picture 16-239). Each pixel is six
//  clocks and three parts, because the second clock of the star generator comes a
//  third of a pixel after the first.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             reset,
	input       [2:0] div,         // 0-5 in each pixel
	input       [8:0] x,
	input       [8:0] y,
	input             halt,
	input             turn,        // added: turns the finished picture upside down

	input             flip_x,
	input             flip_y,
	input             stars_on,
	input             cmp,         // simulation
	input      [16:0] star_at,

	input       [3:0] game,
	input       [2:0] bank,        // latches 6002, 6001, 6000

	// processor
	input       [9:0] a,
	input       [7:0] din,
	input             vram_we,
	input             obj_we,
	output      [7:0] vram_q,
	output      [7:0] obj_q,

	// ROM filling
	input             rom_wr,
	input      [16:0] rom_addr,    // from 28000
	input       [7:0] rom_data,

	output reg [23:0] rgb          // one pixel late
);

////////////////////   MEMORY   ////////////////////

reg   [9:0] vaddr;
reg   [7:0] oaddr;
wire  [7:0] vq, oq;
dpram #(10) vram (.clk(clk), .a_addr(a), .a_din(din), .a_we(vram_we), .a_dout(vram_q), .b_addr(vaddr), .b_dout(vq));
dpram #(8)  obj  (.clk(clk), .a_addr(a[7:0]), .a_din(din), .a_we(obj_we), .a_dout(obj_q), .b_addr(oaddr), .b_dout(oq));

// 28000: for each game 1000 bytes for the high bit of the colour, 1000 for the low bit
reg  [11:0] gaddr;
wire  [7:0] g1, g0;
wire        gfx_wr = rom_wr && rom_addr < 17'h14000;
gfxrom rom1 (.clk(clk), .we(gfx_wr & ~rom_addr[12]), .waddr({rom_addr[16:13], rom_addr[11:0]}), .din(rom_data), .addr({game, gaddr}), .dout(g1));
gfxrom rom0 (.clk(clk), .we(gfx_wr &  rom_addr[12]), .waddr({rom_addr[16:13], rom_addr[11:0]}), .din(rom_data), .addr({game, gaddr}), .dout(g0));

// Colour PROM of each game (14000, 32 bytes each), bank PROM (14200)
reg   [4:0] caddr;
wire  [7:0] cq;
rom #(9) clut (.clk(clk), .we(rom_wr && rom_addr[16:9] == 8'hA0), .waddr(rom_addr[8:0]), .din(rom_data), .addr({game, caddr}), .dout(cq));

// The bank PROM turns the top two bits of a character or object number and three
// latches into the number bits of the picture ROMs. Its two highest inputs belong to
// the slot: 0 for a game wired as Moon Cresta, 1 as Uniwars, 2 as Batman part 2.
function [1:0] slot(input [3:0] g);
	case (g)
		4'd1:    slot = 2'd0;
		4'd5:    slot = 2'd2;
		default: slot = 2'd1;
	endcase
endfunction
reg   [2:0] paddr;             // 1 character 0 object, top two bits of the number
wire  [7:0] pq;
rom #(8) banks (.clk(clk), .we(rom_wr && rom_addr[16:8] == 9'h142), .waddr(rom_addr[7:0]), .din(rom_data),
	.addr({slot(game), paddr[2], bank[2], bank[0], bank[1], paddr[1:0]}), .dout(pq));
wire  [2:0] top = {pq[0], pq[1], pq[2]};

////////////////////   CHARACTERS   ////////////////////

// Read during the 8 pixels before they are shown
wire  [8:0] yn    = !x[8] ? y : (y == 9'd263) ? 9'd0 : y + 9'd1;
wire  [7:0] my    = yn[7:0] ^ {8{turn}};
wire  [7:0] ty    = my ^ {8{flip_y}};
wire        tdir  = flip_x ^ turn;
wire  [4:0] col   = (x[8] ? 5'd0 : x[7:3] + 5'd1) ^ {5{tdir}};
wire        tslot = !x[8] || (x[8:3] == 6'd47);
wire  [5:0] step  = {x[2:0], 3'd0} - {2'd0, x[2:0], 1'b0} + div;     // 0-47 within the 8 pixels

reg   [7:0] scroll, code, t1, t0, s1, s0;
reg   [2:0] tcol, scol;
wire  [7:0] row = ty + scroll;

////////////////////   OBJECTS AND SHOTS   ////////////////////

// Between two lines: shots first, then objects 7 to 0 into the line buffer, so that lower numbers end on top
reg   [8:0] st;
always @(posedge clk) st <= (x == 9'd256 && div == 0) ? 9'd0 : (st == 9'd511) ? st : st + 1'd1;
wire        shots = st < 9'd64;
wire  [8:0] so    = st - 9'd64;
wire        objs  = !shots && so < 9'd320;
reg   [2:0] objn;                              // counts the 8 objects
wire  [2:0] num   = ~objn;
reg   [5:0] os;                                // step in the object, 0-39
always @(posedge clk) begin
	if (!objs) begin objn <= 0; os <= 0; end
	else if (os == 6'd39) begin os <= 0; objn <= objn + 1'd1; end
	else os <= os + 1'd1;
end

reg         shell_on, miss_on, shell_n, miss_n;
reg   [7:0] shell_x, miss_x, shell_xn, miss_xn;
wire  [2:0] bn = st[5:3];
wire  [7:0] by = my ^ {8{flip_y}};
wire  [7:0] bmy = (bn < 3'd3) ? (flip_y ? ~(my - 8'd1) : my - 8'd1) : by;
wire  [7:0] bsum = oq + bmy;

reg         bhit;
reg   [7:0] ob0, ob1, ob3, g1a, g0a;
reg   [2:0] ob2;
wire  [7:0] sy0 = 8'd240 - (ob0 - {7'd0, num < 3'd3});
wire  [7:0] sy  = flip_y ? 8'd240 - sy0 : sy0;
wire  [7:0] dy  = my - sy;
wire  [3:0] srow = dy[3:0] ^ {4{ob1[7] ^ flip_y}};
wire  [7:0] sx0 = ob3 + 8'd1;
wire  [7:0] sx  = flip_x ? 8'd240 - sx0 : sx0;
wire        hf  = ob1[6] ^ flip_x;
wire  [4:0] px  = os[4:0] - 5'd18;             // valid for steps 18-33
wire  [8:0] lx  = {1'b0, sx} + {5'd0, px[3:0]};
wire  [3:0] pp  = px[3:0] ^ {4{hf}};
wire  [1:0] pix = {pp[3] ? g1[~pp[2:0]] : g1a[~pp[2:0]], pp[3] ? g0[~pp[2:0]] : g0a[~pp[2:0]]};
wire        in_clip = !lx[8] && (flip_x ? lx[7:0] <= 8'd238 : lx[7:0] >= 8'd17);
wire        lb_draw = objs && os >= 6'd18 && os < 6'd34 && dy < 8'd16 && pix != 0 && in_clip;

always @(posedge clk) begin
	// defaults for the characters
	if (tslot) begin
		case (step)
			6'd0:  oaddr <= {2'd0, col, 1'b0};
			6'd1:  oaddr <= {2'd0, col, 1'b1};
			6'd2:  scroll <= oq;
			6'd3:  begin tcol <= oq[2:0]; vaddr <= {row[7:3], col}; end
			6'd5:  begin code <= vq; paddr <= {1'b1, vq[7:6]}; end
			6'd7:  gaddr <= {top, code[5:0], row[2:0]};
			6'd9:  begin t1 <= g1; t0 <= g0; end
			default: ;
		endcase
	end
	if (div == 3'd5) begin
		if (tslot && x[2:0] == 3'd7) begin
			scol <= tcol;
			s1 <= tdir ? {t1[0],t1[1],t1[2],t1[3],t1[4],t1[5],t1[6],t1[7]} : t1;
			s0 <= tdir ? {t0[0],t0[1],t0[2],t0[3],t0[4],t0[5],t0[6],t0[7]} : t0;
		end
		else begin s1 <= s1 << 1; s0 <= s0 << 1; end
	end
	// the 8 shots: line at 61, 65.. place at 63, 67..
	if (x[8] && shots) begin
		if (st == 0) begin shell_n <= 0; miss_n <= 0; end
		if (st[2:0] == 3'd1) oaddr <= {3'b011, bn, 2'd1};
		if (st[2:0] == 3'd2) oaddr <= {3'b011, bn, 2'd3};
		if (st[2:0] == 3'd3 && bsum == 8'hFF) begin
			if (bn == 3'd7) miss_n <= 1; else shell_n <= 1;
		end
		if (st[2:0] == 3'd3) bhit <= (bsum == 8'hFF);
		if (st[2:0] == 3'd4 && bhit) begin
			if (bn == 3'd7) miss_xn <= oq; else shell_xn <= oq;
		end
	end
	// the 8 objects
	if (objs) case (os)
		6'd0:  oaddr <= {3'b010, num, 2'd0};
		6'd1:  oaddr <= {3'b010, num, 2'd1};
		6'd2:  begin oaddr <= {3'b010, num, 2'd2}; ob0 <= oq; end
		6'd3:  begin oaddr <= {3'b010, num, 2'd3}; ob1 <= oq; paddr <= {1'b0, oq[5:4]}; end
		6'd4:  ob2 <= oq[2:0];
		6'd5:  ob3 <= oq;
		6'd7:  gaddr <= {top, ob1[3:0], srow[3], 1'b0, srow[2:0]};
		6'd9:  begin g1a <= g1; g0a <= g0; gaddr[3] <= 1; end
		default: ;
	endcase
	if (x == 9'd383 && div == 3'd5) begin
		shell_on <= shell_n; shell_x <= shell_xn; miss_on <= miss_n; miss_x <= miss_xn;
	end
end

// line buffer: filled between the lines, read and cleared while the line is shown
wire  [7:0] mx = x[7:0] ^ {8{turn}};
reg   [4:0] lmem[0:255];
reg   [4:0] lq;
wire        lb_clr = !x[8] && div == 3'd3;
always @(posedge clk) begin
	if (lb_draw | lb_clr) lmem[lb_clr ? mx : lx[7:0]] <= lb_clr ? 5'd0 : {ob2, pix};
	lq <= lmem[mx];
end

////////////////////   STARS   ////////////////////

// 17 bits, two clocks for each pixel of 256 x 256. Two clocks are left out in each picture
// (not when the picture is turned by the program), which makes the stars move.
function [16:0] fwd(input [16:0] r); fwd = {r[12] ^ ~r[0], r[16:1]}; endfunction
function [16:0] bwd(input [16:0] r); bwd = {r[15:0], ~(r[16] ^ r[11])}; endfunction
function [6:0] star(input [16:0] r); star = {(r & 17'h1FE01) == 17'h1FE00, ~r[8:3]}; endfunction

reg  [16:0] sr = 0, fs = 0, rs = 0, nx = 0;
reg         h_d = 0;
reg         run = 0, on_d = 0;
reg   [6:0] sa, sb;                            // of the first and the second clock
wire        area  = !x[8] && !y[8];
wire        sclk  = area && (div == 3'd0 || div == 3'd3);
wire        skip  = (x == 9'd255 && y == 9'd255 && !flip_x);
// simulation: the first clock of the stars is at a given place, to compare with MAME
wire [17:0] here  = {1'b0, y[7:0], x[7:0], div[1]};
always @(posedge clk) begin
	on_d <= stars_on;
	if (cmp) begin
		if (sclk && !run && stars_on && on_d && here == {1'b0, star_at}) begin run <= 1; sr <= fwd(17'd0); end
	end
	else if (stars_on) run <= 1;
	if (sclk && run && !skip) sr <= fwd(sr);
	if (x == 9'd383 && y == 9'd263 && div == 3'd5) begin
		// a pause shows the same picture again; then it goes on where it was
		h_d <= halt;
		if (halt) begin sr <= fs; rs <= fs; if (!h_d) nx <= sr; end
		else if (h_d) begin sr <= nx; rs <= nx; fs <= nx; end
		else begin fs <= sr; rs <= sr; end
	end
	else if (sclk) rs <= bwd(rs);
	if (div == 3'd0) sa <= run ? star(turn ? rs : sr) : 7'd0;
	if (div == 3'd3) sb <= run ? star(turn ? rs : sr) : 7'd0;
	if (!stars_on || reset) begin run <= 0; sr <= 0; end
end

////////////////////   COLOURS   ////////////////////

// resistors: 1000, 470 and 220 ohm for red and green, 470 and 220 for blue; stars 150 and 100 ohm
function [7:0] c3(input [2:0] b);
	case (b) 3'd0: c3 = 8'd0; 3'd1: c3 = 8'd29; 3'd2: c3 = 8'd62; 3'd3: c3 = 8'd91; 3'd4: c3 = 8'd133; 3'd5: c3 = 8'd162; 3'd6: c3 = 8'd195; 3'd7: c3 = 8'd224; endcase
endfunction
function [7:0] c2(input [1:0] b);
	case (b) 2'd0: c2 = 8'd0; 2'd1: c2 = 8'd69; 2'd2: c2 = 8'd148; 2'd3: c2 = 8'd217; endcase
endfunction
function [7:0] cs(input [1:0] b);
	case (b) 2'd0: cs = 8'd0; 2'd1: cs = 8'd194; 2'd2: cs = 8'd214; 2'd3: cs = 8'd255; endcase
endfunction

wire  [8:0] shp = {1'b0, mx} + {1'b0, shell_x};
wire  [8:0] mip = {1'b0, mx} + {1'b0, miss_x};
reg         p_shell, p_miss, p_full, q_shell, q_miss, q_full, gate, q_gate;
reg   [7:0] q_col;
reg   [6:0] qa, qb;

reg   [6:0] snow;
always @* begin
	// third 0: clock 1, thirds 1 and 2: clock 2; the other way round when turned
	case (div)
		3'd0, 3'd1: snow = qa;
		3'd2, 3'd3: snow = turn ? qa : qb;
		default:    snow = qb;
	endcase
end
always @(posedge clk) begin
	if (div == 3'd1) begin
		caddr   <= (lq[1:0] != 0) ? lq : {scol, s1[7], s0[7]};
		p_full  <= (lq[1:0] != 0) || s1[7] || s0[7];
		p_shell <= shell_on && shp >= 9'd251 && shp <= 9'd254;
		p_miss  <= miss_on  && mip >= 9'd251 && mip <= 9'd254;
		gate    <= y[0] ^ turn ^ mx[3];
	end
	if (div == 3'd5) begin
		q_col <= cq; q_full <= p_full; q_shell <= p_shell; q_miss <= p_miss; q_gate <= gate; qa <= sa; qb <= sb;
	end
	if (~div[0]) begin
		if (q_miss)                  rgb <= 24'hFFFF00;
		else if (q_shell)            rgb <= 24'hFFFFFF;
		else if (q_full)             rgb <= {c3(q_col[2:0]), c3(q_col[5:3]), c2(q_col[7:6])};
		else if (q_gate && snow[6])  rgb <= {cs({snow[4], snow[5]}), cs({snow[2], snow[3]}), cs({snow[0], snow[1]})};
		else                         rgb <= 24'h000000;
	end
end

endmodule

// 40960 bytes, one write and one registered read port
module gfxrom
(
	input             clk,
	input             we,
	input      [15:0] waddr,
	input       [7:0] din,
	input      [15:0] addr,
	output reg  [7:0] dout
);
reg [7:0] mem[0:40959];
always @(posedge clk) begin
	if (we) mem[waddr] <= din;
	dout <= mem[addr];
end
endmodule
