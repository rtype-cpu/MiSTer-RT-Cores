//
// 5 MHz dots, 320 a line: 15.625 kHz. 312 lines are 50.08 Hz as on the board, 282 lines are 55.41 Hz.
// Picture: 248 x 192.
//
module video_timing #(parameter EXTRA = 0)     // EXTRA: dots added to the last line (simulation)
(
	input            clk, ce_pix,
	input            slow,           // 312 lines, taken over at the end of a picture
	input      [3:0] h_adj, v_adj,
	output reg [8:0] h = 0,
	output reg [8:0] v = 0,
	output reg       hblank = 1, vblank = 1, hsync = 0, vsync = 0,
	output           line_end
);
reg        slow_r = 0;
reg [8:0]  more = 0;
wire [8:0] last = slow_r ? 9'd311 : 9'd281;
assign line_end = ce_pix & (h == 9'd319) & (v != last || more == EXTRA);

// The position is taken over at the end of a picture too, so every sync pulse stays whole while it changes
reg  [3:0] ha = 0, va = 0;
wire [8:0] hs0 = 9'd262 + {{5{ha[3]}}, ha};
wire [8:0] vs0 = (slow_r ? 9'd248 : 9'd230) + {{5{va[3]}}, va};
always @(posedge clk) if (ce_pix) begin
	h <= h + 1'd1;
	if (h == 9'd319) begin
		if (v == last && more != EXTRA) begin h <= h; more <= more + 1'd1; end
		else begin
			h <= 0; more <= 0; v <= v + 1'd1;
			if (v == last) begin v <= 0; slow_r <= slow; ha <= h_adj; va <= v_adj; end
		end
	end
	hblank <= h >= 9'd248;
	vblank <= v >= 9'd192;
	if (h == hs0) hsync <= 1;
	if (h == hs0 + 9'd23) hsync <= 0;
	if (h == hs0) vsync <= v >= vs0 && v < vs0 + 9'd3;
end
endmodule
