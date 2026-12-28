//
// The board draws 424 x 256 dots: 16.9 kHz, 66 pictures a second, too fast for a 15 kHz monitor.
// Its pictures go into a memory for three pictures, and a second generator shows the newest complete
// one with 456 x 262 dots: 15.70 kHz, 59.92 Hz. A picture is always shown whole; about six a second
// are not shown. The dot clock is the same, so the picture keeps its width.
//
// Narrow picture, not on the board: for upright monitors that hide the first or last lines. The dark part of each line is
// shorter, so the lines lie closer together, and there are more dark lines: the picture rate stays near 59 Hz.
//   narrow 1: 445 x 272, 16.09 kHz, 59.15 Hz, lines 2.4 % closer
//   narrow 2: the same signal, and 230 lines are shown instead of 240. At ten places five lines become four: each dot across the
//             lines leaves out the one that looks like its neighbour, so no stroke of a letter gets lost (see "Ten places").
//
module retime
(
	input             clk,
	input             ce,           // 7.159 MHz
	input             px_we,
	input       [8:0] px_x,
	input       [7:0] px_y, px_c,
	input             px_end,       // picture complete

	input             original,     // 424 x 256 instead
	input             flip,
	input       [1:0] narrow,       // 0 off; not with original
	input signed [3:0] h_adj, v_adj,
	output reg  [7:0] c,
	output reg        hblank, vblank, hsync, vsync
);
function [17:0] place(input [1:0] b, input [7:0] y, input [8:0] x);
	place = (b[1] ? 18'd153600 : b[0] ? 18'd76800 : 18'd0) + {2'd0, y, 8'd0} + {4'd0, y, 6'd0} + x;
endfunction
reg  [7:0] mem [0:230399] /* synthesis ramstyle = "no_rw_check, M10K" */;
reg [17:0] wa, ra;
reg  [7:0] wd, q;
reg        we = 0, end_d = 0;
reg  [1:0] wb = 0, last = 2, rb = 2;        // written, newest complete, shown
wire [1:0] rb_n;
wire [1:0] free = (wb != 0 & rb_n != 0) ? 2'd0 : (wb != 1 & rb_n != 1) ? 2'd1 : 2'd2;
reg  [8:0] h = 0, v = 0;
// Settings are taken over in the last line of a picture, which then stays the last (fin), and the place moves by one step each time, so no
// sync gets lost, doubled or late.
reg        orig = 0, turned = 0, fin = 0;
reg  [1:0] nar = 0, vs_n = 0;
reg signed [3:0] ha = 0, va = 0;
wire [8:0] ht = orig ? 9'd423 : nar != 0 ? 9'd444 : 9'd455;
wire [8:0] vt = orig ? 9'd255 : nar != 0 ? 9'd271 : 9'd261;
wire [8:0] vis = nar[1] ? 9'd230 : 9'd240;            // lines shown
wire       next = ce & h >= ht & v == 9'd240;       // choose while nothing is shown
assign     rb_n = next ? last : rb;
always @(posedge clk) begin
	we <= px_we; wa <= place(wb, px_y, px_x); wd <= px_c;
	if (we) mem[wa] <= wd;
	q <= mem[ra];
	rb <= rb_n;
	if (px_end) begin last <= wb; end
	if (end_d) wb <= free;
	end_d <= px_end;
end

// 28 of 456 dots before the sync, moved by 2 dots and 1 line a step. The sync stays inside the dark part.
wire [8:0] hs = (orig ? 9'd348 : nar != 0 ? 9'd361 : 9'd366) - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vm = (orig ? 9'd246 : nar[1] ? 9'd242 : nar[0] ? 9'd251 : 9'd249) - {{5{va[3]}}, va};
wire [8:0] vs = (orig & vm > 9'd252) ? 9'd252 : vm < vis + 9'd1 ? vis + 9'd1 : vm;

// Ten places (narrow 2): the lines first to first + 4 of the board's picture become four. "s" is the one that is left out, found anew for
// each dot h along the line: one that is equal to the line before or after it. It stays the same as long as it can, so that letters keep
// their shape. It may change where all of the lines are equal, which nobody sees, or where it has to; then the one is taken that can
// stay for the longest time, looking 16 dots ahead. All four lines read the same dots and so come to the same result.
function [8:0] place10(input [7:0] l);                // {in_ten, first}
	place10 = 9'd0;
	if (l >= 8'd1   & l < 8'd6)   place10 = {1'b1, 8'd1};
	if (l >= 8'd13  & l < 8'd18)  place10 = {1'b1, 8'd13};
	if (l >= 8'd25  & l < 8'd30)  place10 = {1'b1, 8'd25};
	if (l >= 8'd87  & l < 8'd92)  place10 = {1'b1, 8'd87};
	if (l >= 8'd104 & l < 8'd109) place10 = {1'b1, 8'd104};
	if (l >= 8'd121 & l < 8'd126) place10 = {1'b1, 8'd121};
	if (l >= 8'd149 & l < 8'd154) place10 = {1'b1, 8'd149};
	if (l >= 8'd181 & l < 8'd186) place10 = {1'b1, 8'd181};
	if (l >= 8'd221 & l < 8'd226) place10 = {1'b1, 8'd221};
	if (l >= 8'd233 & l < 8'd238) place10 = {1'b1, 8'd233};
endfunction
reg  [7:0] y = 0, first = 0;                          // y never stands on the fifth line of a place
reg        in_ten = 0;
wire [7:0] y_next = turned ? y - 1'd1 : y + 1'd1;
wire [8:0] p_next = place10(y_next);
wire [7:0] y_far  = (nar[1] & p_next[8] & y_next == p_next[7:0] + 8'd4) ? (turned ? y - 2'd2 : y + 2'd2) : y_next;
wire [8:0] p_y    = place10(y);

reg  [2:0] t = 0, s = 2, best = 2;                    // t: clock within the dot, 0 is the first with the new h
reg  [4:0] len = 0;
reg  [7:0] shown = 0, q_b = 0;
wire       same = {q[7], q[5:0]} == {q_b[7], q_b[5:0]};  // two blues that differ in the weakest bit are the dotted strip: taken as one
reg  [6:0] eq = 0;                                    // [i]: line first-1+i is equal to the next
reg [15:0] ok [0:4];                                  // for each of the five lines, dots h+1 (bit 0) to h+16
reg [15:0] flat = 0;
wire [8:0] ahead = h >= 9'd428 ? h - 9'd428 : h + 9'd17;   // dot that is read during h (445 dots a line)
wire [8:0] x_n   = h >= ht ? 9'd0 : h + 1'd1;
wire [2:0] who   = t == 3'd3 ? 3'd2 : t == 3'd4 ? 3'd1 : t == 3'd5 ? 3'd3 : t == 3'd6 ? 3'd0 : 3'd4;
wire [2:0] s_at  = x_n == 0 ? 3'd2 : s;               // each line starts in the middle
wire [2:0] who_n = t == 3'd2 ? s_at : who;
function [4:0] stay(input [15:0] o);
	integer i; reg go;
	stay = 0; go = 1;
	for (i = 0; i < 16; i = i + 1) if (go & o[i]) stay = stay + 1'd1; else go = 0;
endfunction
wire [4:0] len_n = stay(ok[who_n]);
wire       more  = t == 3'd2 | len_n > len;
wire       away  = flat[0] | ~ok[s_at][0];
wire [5:0] eq_n  = {same, eq[6:2]};            // complete when the last of the seven lines is there
wire [7:0] y_own = y + (nar[1] & in_ten & y >= first + s);
reg        ahead_v = 0;
integer k;
always @(posedge clk) begin
	t <= ce ? 3'd0 : t + 1'd1;
	// lines first-1 to first+5 are asked for in clock 1 to 7, their dots are there two clocks later
	if (t != 3'd2) begin q_b <= q; eq <= {same, eq[6:1]}; end
	if (t == 3'd2) shown <= q;
	if (t == 3'd7) ahead_v <= ahead < 9'd320;
	if (t == 3'd1) begin
		for (k = 0; k < 5; k = k + 1) ok[k] <= {ahead_v & (eq_n[k] | eq_n[k + 1]), ok[k][15:1]};
		flat <= {ahead_v & (&eq_n), flat[15:1]};
	end
	if (t >= 3'd2 & more) begin len <= len_n; best <= who_n; end
	if (t == 3'd7) s <= (away & (more ? len_n != 0 : len != 0)) ? (more ? who_n : best) : s_at;
end

always @(posedge clk) begin
	if (ce) begin
		if (h == 0 & v >= vt) begin fin <= 1; orig <= original; turned <= flip; nar <= original ? 2'd0 : narrow; if (ha != h_adj) ha <= ha < h_adj ? ha + 4'sd1 : ha - 4'sd1; if (va != v_adj) va <= va < v_adj ? va + 4'sd1 : va - 4'sd1; end
		if (h >= ht) begin h <= 0; v <= (fin | v >= vt) ? 9'd0 : v + 1'd1; fin <= 0; end else h <= h + 1'd1;
		hblank <= h >= 9'd320;
		vblank <= v >= vis;
		hsync  <= h >= hs & h < hs + 9'd34;
		if (h == hs) begin
			if (v == vs) begin vsync <= 1; vs_n <= 2'd2; end
			else if (vs_n != 0) vs_n <= vs_n - 1'd1; else vsync <= 0;
		end
		c <= (h < 9'd320 & v < vis) ? shown : 8'd0;
	end
	if (ce & h == 9'd330) y <= v >= vis ? (turned ? 8'd239 : 8'd0) : y_far;
	{in_ten, first} <= p_y;
	ra <= t == 3'd0 ? place(rb, y_own, turned ? 9'd319 - h : h)
	                : place(rb, first + t - 8'd2, turned ? 9'd319 - ahead : ahead);
end
endmodule
