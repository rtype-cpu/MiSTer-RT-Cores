//============================================================================
//  Picture timing
//
//  The board has a 12 MHz crystal and Data East's BAC06 and MXC06. Boards with
//  the same chips and the same crystal (RoboCop and others) run the pixels at
//  6 MHz with 384 per line and 272 lines: 15.625 kHz and 57.44 Hz, picture
//  256 x 240 in lines 8 to 247. The Deep's own numbers have not been measured.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj,    // signed, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps up, 2 line steps down
	output reg [8:0] h = 0,    // 0-255 picture
	output reg [8:0] v = 0,    // 8-247 picture
	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] H_TOTAL = 9'd384, HS_START = 9'd304, HS_LEN = 9'd28;
localparam [8:0] V_TOTAL = 9'd272, VS_START = 9'd262, VS_LEN = 9'd3;

// a later sync puts the picture further left or up
wire [8:0] hs_at = HS_START - {{4{h_adj[3]}}, h_adj, 1'b0};
wire [8:0] vs_sum = VS_START - (v_adj[3] ? {5'h1F, v_adj} : {4'd0, v_adj, 1'b0});
wire [8:0] vs_at = (vs_sum >= V_TOTAL) ? vs_sum - V_TOTAL : vs_sum;

wire       h_end  = (h == H_TOTAL - 1'd1);
wire [8:0] h_next = h_end ? 9'd0 : h + 1'd1;
wire [8:0] v_next = !h_end ? v : (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
reg  [1:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	h      <= h_next;
	v      <= v_next;
	hblank <= h_next[8];
	vblank <= (v_next < 9'd8) || (v_next > 9'd247);
	hsync  <= (h_next >= hs_at) && (h_next < hs_at + HS_LEN);
	// starts and ends with a line sync
	if (h_next == hs_at) begin
		if (v_next == vs_at) begin vsync <= 1; vs_cnt <= VS_LEN[1:0]; end
		else if (vs_cnt > 1) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
