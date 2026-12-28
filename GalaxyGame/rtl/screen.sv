//============================================================================
//  Picture: the points of the original X-Y display are added up in a page of
//  480 dots x 240 lines with 16 levels, the last complete page is shown.
//
//  A point is as wide as a line is high (two dots) and is shared between the
//  two lines, and the dots, nearest to it. Three pages: one shown, one
//  complete and waiting, one being drawn.
//============================================================================
module screen
(
	input             clk,
	input             reset,

	// points; position in 1/16 line, 0 to 3839, u to the right and v upwards
	input             pt,
	input      [11:0] u, v,
	input       [3:0] amp,
	input             done,        // the picture is complete

	input             horizontal,  // lines run from left to right as the player sees it
	input             flip,
	input             fill,        // stretch to the length of the lines
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix,
	output reg        hblank, vblank, hsync, vsync,
	output reg        frame,       // one clock at the start of the vertical blanking
	output reg  [7:0] level,
	output reg        overflow
);

// ---------------- queue ----------------
reg [28:0] q[0:1023];
reg  [9:0] qw, qr;
reg [28:0] qd;
always @(posedge clk) begin
	overflow <= 0;
	if (pt | done) q[qw] <= {done, amp, u, v};
	qd <= q[qr];
	if (pt | done) begin qw <= qw + 1'd1; overflow <= qw + 1'd1 == qr; end
	if (reset) begin qw <= 0; end
end

// ---------------- pages ----------------
reg  [1:0] front, wait_pg, cur;
reg        waiting, dirty, swap_rq;
reg [14:0] sa, wa;                 // drawing: read and write address
reg [15:0] wd;
reg        wen;
reg [14:0] va;                     // picture: read address
wire [15:0] pq[0:2];
page_ram page0(.clk(clk), .we(wen && cur == 0), .wa(wa), .d(wd), .ra(front == 0 ? va : sa), .q(pq[0]));
page_ram page1(.clk(clk), .we(wen && cur == 1), .wa(wa), .d(wd), .ra(front == 1 ? va : sa), .q(pq[1]));
page_ram page2(.clk(clk), .we(wen && cur == 2), .wa(wa), .d(wd), .ra(front == 2 ? va : sa), .q(pq[2]));
wire [15:0] cq = pq[cur];

// ---------------- drawing ----------------
typedef enum logic [3:0] {CLEAR, IDLE, POP, MAP, SPLIT, ADDR, RD1, RD2, MOD, NEXT} st_t;
st_t st;
reg signed [13:0] l, d;
reg  [3:0] a;
reg        lsel;
reg  [1:0] dsel;
wire signed [9:0] line = l[13:4] + $signed({1'b0, lsel});
wire signed [10:0] dot = d[13:3] + $signed({1'b0, dsel}) - 11'sd1;
wire [4:0] wl = lsel ? {1'b0, l[3:0]} : 5'd16 - l[3:0];
wire [3:0] wdt = dsel == 0 ? 4'd8 - d[2:0] : dsel == 1 ? 4'd8 : {1'b0, d[2:0]};
reg [12:0] amount;
wire [3:0] add = amount[10:7];
wire [3:0] old = cq[{dot[1:0], 2'b00} +: 4];
wire [4:0] sum = old + add;
reg  [14:0] clr;

wire signed [13:0] ul = {2'b00, qd[23:12]}, vl = {2'b00, qd[11:0]};

always @(posedge clk) begin
	wen <= 0;
	if (frame) swap_rq <= 1;
	case (st)
	CLEAR: begin
		wa <= clr; wd <= 0; wen <= 1; clr <= clr + 1'd1;
		if (clr == 28799) st <= IDLE;
		if (swap_rq) begin swap_rq <= 0; if (waiting) begin front <= wait_pg; waiting <= 0; end end
	end
	IDLE: begin
		if (swap_rq) begin swap_rq <= 0; if (waiting) begin front <= wait_pg; waiting <= 0; end end
		else if (qr != qw) begin st <= POP; end
	end
	POP: st <= MAP;
	MAP: begin
		qr <= qr + 1'd1;
		case ({horizontal, flip})
			0: begin l <= 14'sd3824 - ul; d <= 14'sd3840 - vl; end
			1: begin l <= ul;             d <= vl; end
			2: begin l <= 14'sd3824 - vl; d <= ul; end
			3: begin l <= vl;             d <= 14'sd3840 - ul; end
		endcase
		a <= qd[27:24]; lsel <= 0; dsel <= 0; clr <= 0;
		if (qd[28]) begin
			if (dirty) begin
				dirty <= 0; waiting <= 1; wait_pg <= cur; st <= CLEAR;
				cur <= waiting ? wait_pg : 2'd3 - front - cur;
			end
			else st <= IDLE;
		end
		else begin dirty <= 1; st <= SPLIT; end
	end
	SPLIT: begin amount <= wl * wdt * a + 13'd64; sa <= line * 15'd120 + dot[10:2]; st <= ADDR; end
	ADDR: st <= (add == 0 || line < 0 || line > 239 || dot < 0 || dot > 479) ? NEXT : RD1;
	RD1: st <= MOD;
	MOD: begin
		wa <= sa; wen <= 1; wd <= cq;
		wd[{dot[1:0], 2'b00} +: 4] <= sum[4] ? 4'd15 : sum[3:0];
		st <= NEXT;
	end
	NEXT: begin
		st <= SPLIT;
		if (dsel != 2) dsel <= dsel + 1'd1;
		else begin dsel <= 0; lsel <= 1; if (lsel) st <= IDLE; end
	end
	default: st <= IDLE;
	endcase
	if (reset) begin
		st <= CLEAR; clr <= 0; qr <= 0; front <= 0; cur <= 1; wait_pg <= 2; waiting <= 0; dirty <= 0; swap_rq <= 0;
	end
end

// ---------------- 15.86 kHz, 60.07 Hz ----------------
// 39.583 MHz, 2496 clocks per line, 264 lines. A dot is 3 clocks (square
// picture) or 4 (stretched), both around the same centre.
reg [11:0] h;
reg  [8:0] vc;
reg  [1:0] div;
reg  [8:0] px;
reg  [7:0] ln;
reg [14:0] la;
// Settings are taken over at one place, in the middle of the picture and far
// from both syncs, so that every sync pulse stays whole
reg   [3:0] ha, va_adj;
reg         wide;
wire [12:0] hs_raw = 13'd2432 - ({{9{ha[3]}}, ha} * 13'd12);
wire        hs_next = hs_raw >= 13'd2496;            // the pulse starts in the next line
wire [11:0] hs_at = hs_next ? hs_raw[11:0] - 12'd2496 : hs_raw[11:0];
reg  [11:0] hs_cnt;
wire [8:0]  vs_raw = 9'd245 - {{5{va_adj[3]}}, va_adj};
wire [8:0]  vs_at = (vs_raw < 9'd240 ? 9'd240 : vs_raw) + {8'd0, hs_next};  // never inside the picture
wire [11:0] h0 = wide ? 12'd397 : 12'd637;
wire [11:0] h1 = wide ? 12'd397 + 12'd1920 : 12'd637 + 12'd1440;
reg         act, hact;
reg   [1:0] nib;
wire [15:0] fq = pq[front];
wire  [3:0] pix = fq[{nib, 2'b00} +: 4];
reg         de;
function [7:0] gam(input [3:0] k); case (k)
	0: gam = 0;
	1: gam = 74;
	2: gam = 102;
	3: gam = 123;
	4: gam = 140;
	5: gam = 155;
	6: gam = 168;
	7: gam = 180;
	8: gam = 192;
	9: gam = 202;
	10: gam = 212;
	11: gam = 221;
	12: gam = 230;
	13: gam = 239;
	14: gam = 247;
	15: gam = 255;
endcase endfunction

wire dot_ce = wide ? div == 3 : div == 2;
always @(posedge clk) begin
	frame <= 0; ce_pix <= 0;
	h <= h + 1'd1;
	if (h == 2495) begin
		h <= 0;
		vc <= vc == 263 ? 9'd0 : vc + 1'd1;
		if (vc == 239) frame <= 1;
		la <= (vc == 263) ? 15'd0 : la + 15'd120;
	end
	if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	hsync <= hs_cnt != 0;
	if (h == 1400 && vc == 120) begin ha <= h_adj; va_adj <= v_adj; end
	if (frame) wide <= fill;
	if (h == hs_at) begin
		hs_cnt <= 186;
		vsync <= vc >= vs_at && vc < vs_at + 9'd3;
	end

	// Reading: the address goes out with a dot, the dot comes out with the next one
	div <= dot_ce ? 2'd0 : div + 1'd1;
	if (h == h0) div <= 0;
	if (dot_ce) begin
		ce_pix <= 1;
		hact <= h > h0 && h <= h1;                   // also runs during the vertical blanking
		act <= h > h0 && h <= h1 && vc < 240;
		px  <= (h > h0 && h <= h1) ? px + 1'd1 : 9'd0;
		va  <= la + px[8:2];
		nib <= px[1:0];
		hblank <= !hact;
		vblank <= vc >= 240;
		level  <= act ? gam(pix) : 8'd0;
	end
	if (reset) begin h <= 0; vc <= 240; la <= 0; hs_cnt <= 0; vsync <= 0; ha <= h_adj; va_adj <= v_adj; wide <= fill; end
end

endmodule

module page_ram
(
	input             clk,
	input             we,
	input      [14:0] wa, ra,
	input      [15:0] d,
	output reg [15:0] q
);
(* ramstyle = "M10K, no_rw_check" *) reg [15:0] mem[0:32767];
always @(posedge clk) begin
	if (we) mem[wa] <= d;
	q <= mem[ra];
end
endmodule
