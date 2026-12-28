//
// Seta X1-001 / X1-002: 512 sprites of 16 x 16 dots over 16 columns of tiles.
// Each line is drawn into a line buffer while the line before it is shown: first the columns,
// then the sprites, the lowest number last.
//
module x1_001
(
	input             clk,          // 48 MHz
	input             reset,

	// processor
	input      [11:0] addr,
	input       [7:0] din,
	input             we_lo,        // A000-AFFF: tile number, horizontal position
	input             we_hi,        // B000-BFFF: flips, colour
	input             we_y,         // E000-E2FF: vertical positions, scroll
	input             we_ctl,       // E300-E303
	input             we_bg,        // E800
	output      [7:0] q_lo, q_hi, q_y,

	// beam
	input             line,         // one clock at the start of each line
	input       [7:0] next,         // number of the line to draw
	input             next_on,      // it is in the picture
	input       [2:0] sub,          // 0-4 or 0-5, clock within a dot
	input       [8:0] h,
	input             buf_show,
	output reg  [8:0] pen,          // colour number of dot h, valid at sub 3

	// tile rows
	output reg        gfx_req,
	output reg [15:0] gfx_addr,
	input             gfx_ack,
	input      [63:0] gfx_q,
	input             gfx_ok,

	output reg        over          // a line was not finished in time (test only)
);

localparam [8:0] BACK = 9'h1F0;     // colour where nothing is drawn

reg [7:0] ctl [0:3];
reg       opaque;
always @(posedge clk) begin
	if (we_ctl) ctl[addr[1:0]] <= din;
	if (we_bg)  opaque <= din[7];
	if (reset) begin ctl[0] <= 8'hFF; ctl[1] <= 8'hFF; ctl[2] <= 8'hFF; ctl[3] <= 8'hFF; opaque <= 0; end
end
wire        flip    = ctl[0][6];
wire  [3:0] first   = {ctl[0][1:0], 2'b00};
wire        bank    = ctl[1][6] == ctl[1][5];
wire  [4:0] columns = ctl[1][3:0] == 1 ? 5'd16 : {1'b0, ctl[1][3:0]};
wire [15:0] left    = {ctl[3], ctl[2]};

////////////////////   MEMORY   ////////////////////

reg  [11:0] va;
wire [15:0] vq;
dpram #(12) ram_lo (.clk(clk), .a_addr(addr), .a_din(din), .a_we(we_lo), .a_q(q_lo), .b_addr(va), .b_din(8'd0), .b_we(1'b0), .b_q(vq[7:0]));
dpram #(12) ram_hi (.clk(clk), .a_addr(addr), .a_din(din), .a_we(we_hi), .a_q(q_hi), .b_addr(va), .b_din(8'd0), .b_we(1'b0), .b_q(vq[15:8]));

reg   [8:0] ya;
wire  [7:0] yq, y_cpu, sq, s_cpu;
reg   [7:0] sa;
reg         y_sel;
dpram #(9) ram_y (.clk(clk), .a_addr(addr[8:0]), .a_din(din), .a_we(we_y & ~addr[9]), .a_q(y_cpu), .b_addr(ya), .b_din(8'd0), .b_we(1'b0), .b_q(yq));
dpram #(8) ram_s (.clk(clk), .a_addr(addr[7:0]), .a_din(din), .a_we(we_y &  addr[9]), .a_q(s_cpu), .b_addr(sa), .b_din(8'd0), .b_we(1'b0), .b_q(sq));
always @(posedge clk) y_sel <= addr[9];
assign q_y = y_sel ? s_cpu : y_cpu;

////////////////////   SPRITES ON THIS LINE   ////////////////////

reg   [7:0] r;                      // the line being drawn
reg         rbuf;
reg         go;                     // one clock, starts a line
reg         scan, scan_d;
reg   [8:0] ya_d;
wire  [7:0] srow = flip ? r - yq - 8'd2 : r + yq + 8'd14;
reg   [9:0] hw, hr;                 // hits written, read
wire [12:0] hq;
dpram #(9, 13) hits (.clk(clk), .a_addr(hw[8:0]), .a_din({ya_d, srow[3:0]}), .a_we(scan_d & srow[7:4] == 0), .a_q(),
	.b_addr(hr[8:0]), .b_din(13'd0), .b_we(1'b0), .b_q(hq));

always @(posedge clk) begin
	scan_d <= scan; ya_d <= ya;
	if (scan) begin ya <= ya - 1'd1; if (ya == 0) scan <= 0; end
	if (scan_d & srow[7:4] == 0) hw <= hw + 1'd1;
	if (go) begin scan <= 1; ya <= 9'd511; hw <= 0; scan_d <= 0; end
	if (reset) begin scan <= 0; scan_d <= 0; end
end
wire scanning = scan | scan_d;

////////////////////   TILE LIST   ////////////////////

localparam [3:0] IDLE = 0, COL0 = 1, COL1 = 2, COL2 = 3, COL3 = 4, SPR0 = 5, SPR1 = 6, RD0 = 7, RD1 = 8, RD2 = 9, ASK = 10;
reg   [3:0] st;
reg         pend;                   // a new line waits for its start
reg   [4:0] col;
reg         odd;                    // right half of a column
reg         is_bg;
reg   [7:0] scx;
reg   [8:0] num;                    // sprite number or place in the columns
reg   [3:0] row;
reg  [15:0] code, attr;
wire  [7:0] bt  = flip ? r - 8'hF1 - sq : r + sq - 8'd1;
wire  [3:0] bk  = flip ? -bt[7:4] : bt[7:4];
wire  [3:0] cc  = col[3:0] + first;
wire  [8:0] tx  = is_bg ? {1'b0, scx} + {4'd0, odd, 4'd0} + {left[col[3:0]], 8'd0} : attr[8:0];
wire        off = tx >= 9'd384 && tx <= 9'd496;
wire        fy  = code[14] ^ flip;
// Unused sprites are parked on one line with an empty picture. When the screen turns they can all land on lines
// that are shown, more than there is time for, so a repeat of an empty row is not fetched and drawn again.
wire [15:0] at  = {code[11:0], row ^ {4{fy}}};
reg         blank;                  // the row fetched last has no dots
wire        skip = blank & at == gfx_addr & ~is_bg;

always @* begin
	va = {bank, is_bg, st != RD0, num};
	sa = {col[3:0], st == COL0 ? 4'h4 : 4'h0};
end

// one row travels from the list to the memory, one waits or is being drawn
reg         inflight, full;
reg   [8:0] fx, dx;
reg   [4:0] fc, dc;
reg         ff, df, fo, dop;
reg         drawing;
reg   [2:0] k;
reg  [63:0] dq;

always @(posedge clk) begin
	go <= 0; over <= 0;
	if (line) begin
		pend <= next_on;
		if (st != IDLE | inflight | full | drawing) over <= 1;
		if (!next_on) st <= IDLE;
	end
	if (gfx_ack) gfx_req <= 0;
	if (gfx_ok) begin inflight <= 0; full <= 1; blank <= gfx_q == 0; end

	case (st)
	IDLE: if (pend & ~inflight & ~full & ~drawing) begin
		pend <= 0; go <= 1; r <= next; rbuf <= next[0];
		col <= 0; odd <= 0; hr <= 0;
		st <= COL0;
	end
	COL0: begin is_bg <= 1; st <= col == columns ? SPR0 : COL1; end
	COL1: begin scx <= sq; st <= COL2; end
	COL2: st <= COL3;               // sq: vertical scroll
	COL3: begin num <= {cc, bk, odd}; row <= bt[3:0]; st <= RD0; end
	SPR0: begin is_bg <= 0; if (hr != hw) st <= SPR1; else if (~scanning & ~go) st <= IDLE; end
	SPR1: begin {num, row} <= hq; hr <= hr + 1'd1; st <= RD0; end
	RD0: st <= RD1;
	RD1: begin code <= vq; st <= RD2; end
	RD2: begin attr <= vq; st <= skip ? SPR0 : ASK; end
	ASK: if (off | skip | ~inflight & ~full & ~gfx_req) begin
		if (!off & !skip) begin
			gfx_req <= 1; gfx_addr <= at; inflight <= 1; blank <= 0;
			fx <= tx; fc <= attr[15:11]; ff <= code[15] ^ flip; fo <= is_bg & opaque;
		end
		if (!is_bg) st <= SPR0;
		else if (!odd) begin odd <= 1; num[0] <= 1; st <= RD0; end
		else begin odd <= 0; col <= col + 1'd1; st <= COL0; end
	end
	default: st <= IDLE;
	endcase
	if (pend & st != IDLE) st <= IDLE;      // out of time: the rest of the old line is left out

	if (drawing) begin k <= k + 1'd1; if (k == 7) drawing <= 0; end
	if (full & (~drawing | k == 7)) begin
		full <= 0; drawing <= 1; k <= 0;
		dq <= gfx_q; dx <= fx; dc <= fc; df <= ff; dop <= fo;
	end
	if (reset) begin st <= IDLE; pend <= 0; gfx_req <= 0; inflight <= 0; full <= 0; drawing <= 0; blank <= 0; end
end

////////////////////   LINE BUFFERS   ////////////////////

function [3:0] dot(input [63:0] d, input [3:0] n);
	reg [2:0] b;
	begin
		b = ~n[2:0];
		dot = {d[{n[3], 2'd3, b}], d[{n[3], 2'd2, b}], d[{n[3], 2'd1, b}], d[{n[3], 2'd0, b}]};
	end
endfunction
wire  [3:0] ne = {k, dx[0]}, no = {k, ~dx[0]};      // dots for the even and odd places
wire  [3:0] pe = dot(dq, ne ^ {4{df}}), po = dot(dq, no ^ {4{df}});
wire  [7:0] ae = dx[8:1] + k + dx[0], ao = dx[8:1] + k;
wire        wr = drawing & ~pend & rbuf != buf_show;      // never into the line that is shown
wire  [8:0] qe, qo;
wire        clr = sub == 3 & h[0];
dpram #(9, 9) line_e (.clk(clk), .a_addr({rbuf, ae}), .a_din({dc, pe}), .a_we(wr & (dop | pe != 0)), .a_q(),
	.b_addr({buf_show, h[8:1]}), .b_din(BACK), .b_we(clr), .b_q(qe));
dpram #(9, 9) line_o (.clk(clk), .a_addr({rbuf, ao}), .a_din({dc, po}), .a_we(wr & (dop | po != 0)), .a_q(),
	.b_addr({buf_show, h[8:1]}), .b_din(BACK), .b_we(clr), .b_q(qo));
always @(posedge clk) if (sub == 2) pen <= h[0] ? qo : qe;

endmodule
