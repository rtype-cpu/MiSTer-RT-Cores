//
// The board draws 424 x 256 dots: 16.9 kHz, 66 pictures a second, too fast for a 15 kHz monitor.
// Its pictures go into a memory for three pictures, and a second generator shows the newest complete
// one with 456 x 262 dots: 15.70 kHz, 59.92 Hz. A picture is always shown whole; about six a second
// are not shown. The dot clock is the same, so the picture keeps its width.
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
reg        orig = 0, turned = 0;                    // settings change between two pictures and the place by one step each, so no sync gets lost or late
reg signed [3:0] ha = 0, va = 0;
wire [8:0] ht = orig ? 9'd423 : 9'd455;
wire [8:0] vt = orig ? 9'd255 : 9'd261;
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
wire [8:0] hs = (orig ? 9'd348 : 9'd366) - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vm = (orig ? 9'd246 : 9'd249) - {{5{va[3]}}, va};
wire [8:0] vs = (orig & vm > 9'd252) ? 9'd252 : vm < 9'd241 ? 9'd241 : vm;
always @(posedge clk) begin
	if (ce) begin
		if (h == 0 & v == 9'd240) begin orig <= original; turned <= flip; if (ha != h_adj) ha <= ha < h_adj ? ha + 4'sd1 : ha - 4'sd1; if (va != v_adj) va <= va < v_adj ? va + 4'sd1 : va - 4'sd1; end
		if (h >= ht) begin h <= 0; v <= v >= vt ? 9'd0 : v + 1'd1; end else h <= h + 1'd1;
		hblank <= h >= 9'd320;
		vblank <= v >= 9'd240;
		hsync  <= h >= hs & h < hs + 9'd34;
		if (h == hs) vsync <= v >= vs & v < vs + 9'd3;
		c <= (h < 9'd320 & v < 9'd240) ? q : 8'd0;
	end
	ra <= place(rb, turned ? 8'd239 - v[7:0] : v[7:0], turned ? 9'd319 - h : h);
end
endmodule
