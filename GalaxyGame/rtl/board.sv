//============================================================================
//  Galaxy Game (Computer Recreations, 1971): PDP-11/20 with 4K words of core,
//  KE11-A, KW11-L clock, point display, coin switches and controls.
//
//  The display lights a point when X or Y is written. An odd word in Y is not
//  a position: 401 selects "light on Y", 601 selects "light on X".
//============================================================================
module board
(
	input             clk,         // 39.583333 MHz
	input             reset,
	input             pause,
	input             turbo,       // no instruction times, for the test bench
	input             mains,       // KW11-L, one clock per 1/60 s

	input             load,        // the listing is being loaded
	input             load_wr,
	input       [7:0] load_data,
	output            load_wait,

	input      [15:0] sr, coin,

	input             big_text,    // redraw the texts so that they fit the lines
	output reg        pt,
	output reg [11:0] u, v,
	output reg  [3:0] amp,
	output            done,

	output            io_we,       // for the test bench
	output     [15:0] io_a, io_d,
	output            iack,
	output            halted
);

// ---------------- 10 MHz enable ----------------
reg [6:0] frac;
reg       tick;
always @(posedge clk) begin
	tick <= frac >= 71;
	frac <= frac >= 71 ? frac - 7'd71 : frac + 7'd24;    // 24/95
end

// ---------------- processor ----------------
wire [15:0] ma, md, ipc, r1, r2, r3;
wire  [1:0] be;
wire        we, rd;
wire  [5:0] stall;
reg  [15:0] q;
reg         irq;
wire        ke_work;

pdp11 cpu
(
	.clk(clk), .reset(reset | load | clearing), .hold(pause | (turbo & ke_work)), .tick(tick), .turbo(turbo),
	.ma(ma), .md(md), .be(be), .we(we), .rd(rd), .q(q), .stall(stall),
	.irq(irq), .vector(16'o100), .iack(iack), .rti(done),
	.ipc(ipc), .r1(r1), .r2(r2), .r3(r3), .halted(halted)
);

wire ram_s = ma[15:13] == 0;
wire ke_s  = ma[15:4] == 12'hfec;
assign io_we = we && !ram_s;
assign io_a  = ma;
assign io_d  = md;

// ---------------- core memory ----------------
reg  [7:0] ram_l[0:4095], ram_h[0:4095];
reg [15:0] ram_q;
reg [11:0] la;
reg [15:0] ld;
reg  [1:0] lbe;
wire       lsel = load | clearing;
wire [11:0] ra  = lsel ? la : ma[12:1];
wire [15:0] rdt = lsel ? ld : md;
wire  [1:0] rwe = lsel ? lbe : (we && ram_s) ? be : 2'b00;
integer n;
initial for (n = 0; n < 4096; n = n + 1) begin ram_l[n] = 0; ram_h[n] = 0; end
always @(posedge clk) begin
	if (rwe[0]) ram_l[ra] <= rdt[7:0];
	if (rwe[1]) ram_h[ra] <= rdt[15:8];
	ram_q <= {ram_h[ra], ram_l[ra]};
end

// ---------------- registers ----------------
wire [15:0] ke_q;
ke11 ke(.clk(clk), .reset(reset), .tick(tick), .sel(ke_s), .we(we), .rd(rd), .a(ma[3:1]), .d(md), .q(ke_q), .stall(stall), .work(ke_work));

reg [15:0] x, y, io_q;
reg        lks_ie, lks_mon, on_x;
reg  [1:0] src;
always @(posedge clk) begin
	src <= {ram_s, ke_s};
	case (ma)
		16'o177522: io_q <= y;
		16'o177524: io_q <= coin;
		16'o177532: io_q <= x;
		16'o177534: io_q <= sr;
		16'o177546: io_q <= {8'd0, lks_mon, lks_ie, 6'd0};
		16'o177564: io_q <= 16'o200;           // teletype, always ready
		default:    io_q <= 0;
	endcase
	if (we) case (ma)
		16'o177522: begin y <= md; if (md == 16'o401) on_x <= 0; if (md == 16'o601) on_x <= 1; end
		16'o177532: x <= md;
		16'o177546: begin lks_ie <= md[6]; if (!md[7]) lks_mon <= 0; if (!md[6]) irq <= 0; end
		default: ;
	endcase
	if (iack) irq <= 0;
	if (mains) begin lks_mon <= 1; if (lks_ie) irq <= 1; end
	if (reset | load) begin x <= 0; y <= 0; on_x <= 0; lks_ie <= 0; lks_mon <= 1; irq <= 0; end
end
always @* q = src[1] ? ram_q : src[0] ? ke_q : io_q;

// ---------------- points ----------------
wire wx = we && ma == 16'o177532, wy = we && ma == 16'o177522;
wire light = on_x ? wx : (wy && md != 16'o401 && md != 16'o601);
wire [15:0] px = wx ? md : x, py = wy ? md : y;
function [11:0] fit(input [15:0] p); reg [19:0] t; begin t = p * 4'd15; fit = t[19:8]; end endfunction

// Texts: the program draws them in CHROUT, five columns of seven points with
// R1 between points. The column is counted from the program's own X steps.
reg  [8:0] col;
// The lines of the ships have two points per line of the picture, so each gets
// half the light; the torpedoes are single points that have to be seen.
wire       in_text = ipc == 16'o06656;
wire       in_line = ipc >= 16'o06154 && ipc <= 16'o06410;
wire       in_torp = ipc == 16'o05546;
wire [15:0] up = md - r2;                     // height above the line of the text
reg  [2:0] row;
always @* case (r1)
	16'd128: row = up[9:7];
	16'd256: row = up[10:8];
	16'd192: case (up[10:6]) 3: row = 1; 6: row = 2; 9: row = 3; 12: row = 4; 15: row = 5; 18: row = 6; default: row = 7; endcase
	default: case (up[11:7]) 3: row = 1; 6: row = 2; 9: row = 3; 12: row = 4; 15: row = 5; 18: row = 6; default: row = 7; endcase
endcase
wire       second = col >= 182;               // "TO INITIATE GAME." goes below
wire [11:0] fit_r2 = fit(r2);
wire [7:0] base_v = fit_r2[11:4];
reg  [7:0] tu, tv;
always @* begin
	tu = 8'd45 + col[7:0]; tv = base_v + row;
	case (r1)
		16'd128: begin tu = second ? col[7:0] - 8'd137 : 8'd45 + col[7:0]; tv = second ? base_v - 8'd7 + row : base_v + 8'd4 + row; end
		16'd192: tu = 8'd46 + col[7:0];
		16'd384: begin tu = 8'd43 + {col[6:0], 1'b0}; tv = base_v + {row, 1'b0}; end
		default: ;
	endcase
end
wire small_step = r1 == 128 || r1 == 192 || r1 == 256 || r1 == 384;

always @(posedge clk) begin
	pt <= light;
	if (in_text && big_text && small_step) begin u <= {tu, 4'd0}; v <= {tv, 4'd0}; amp <= 15; end
	else begin u <= fit(px); v <= fit(py); amp <= in_line ? 4'd5 : (in_torp | in_text) ? 4'd15 : 4'd10; end
	if (wx) case (ipc)
		16'o06526: col <= 0;
		16'o06574: col <= col + 9'd7;
		16'o06624, 16'o06630, 16'o06666: col <= col + 1'd1;
		default: ;
	endcase
end

// ---------------- loader ----------------
// The program is the original assembler listing. Address in columns 7 to 12,
// words in 15, 22 and 29, or one byte in 18 to 20.
reg         clearing = 0, load_old;
reg  [12:0] adr;
reg  [15:0] val;
reg   [6:0] c;
reg         has_a, has_w, has_x;
assign load_wait = clearing;
wire [15:0] nv = {val[12:0], load_data[2:0]};
always @(posedge clk) begin
	load_old <= load; lbe <= 0;
	if (load & ~load_old) begin clearing <= 1; la <= 0; ld <= 0; lbe <= 3; c <= 0; has_a <= 0; end
	else if (clearing) begin
		la <= la + 1'd1; lbe <= 3;
		if (&la) begin clearing <= 0; lbe <= 0; end
	end
	else if (load & load_wr) begin
		val <= nv;
		if (load_data == 10 || load_data == 13) begin c <= 0; has_a <= 0; has_w <= 0; has_x <= 0; end
		else begin
			if (!(&c)) c <= c + 1'd1;
			if (c == 8) has_a <= load_data != " ";
			if (c == 12) adr <= nv[12:0];
			if (c == 15) has_w <= load_data != " ";
			if (c == 18 || c == 22 || c == 29) has_x <= load_data != " ";
			if (has_a && (has_w ? c == 20 || ((c == 27 || c == 34) && has_x) : c == 20 && has_x)) begin
				la <= adr[12:1];
				if (has_w) begin ld <= nv; lbe <= 3; adr <= adr + 13'd2; end
				else begin ld <= {nv[7:0], nv[7:0]}; lbe <= {adr[0], ~adr[0]}; adr <= adr + 1'd1; end
			end
		end
	end
end

endmodule
