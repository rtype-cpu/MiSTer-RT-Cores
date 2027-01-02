//============================================================================
//  Picture timing of the Taito Halley's Comet board
//
//  The frame rate measured on a board is 59.50 Hz. The crystal is 19.968 MHz.
//  A quarter of it for the pixels, 320 pixels per line and 262 lines give
//  15.600 kHz and 59.54 Hz. Taito's schematic gives these to a custom chip
//  (MB15511), a box without contents. So the counts and the places of the sync
//  pulses are assumed, as MAME's are.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj,    // signed, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps, 7 is the same as 6
	output reg [8:0] h = 0,    // 0-255 picture
	output reg [8:0] v = 0,    // 8-247 picture
	output reg       hblank,
	output reg       vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_TOTAL = 9'd320, HS_START = 9'd276, HS_LEN = 9'd24;
localparam [8:0] V_TOTAL = 9'd262, VS_START = 9'd253, VS_LEN = 9'd3;

// One line higher than 6, the sync would begin before the picture's last line.
// new places in the middle of the picture, far from every sync pulse
reg  [3:0] h_set = 0, v_set = 0;
always @(posedge clk) if (ce_pix && h == 9'd128 && v == 9'd128) {h_set, v_set} <= {h_adj, (v_adj == 4'd7) ? 4'd6 : v_adj};

wire [8:0] hs_at = HS_START - {{4{h_set[3]}}, h_set, 1'b0};
wire [8:0] vs_at = VS_START - {{5{v_set[3]}}, v_set};
wire [8:0] vs_first = (vs_at >= V_TOTAL) ? vs_at - V_TOTAL : vs_at;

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
		if (v_next == vs_first) begin vsync <= 1; vs_cnt <= VS_LEN[1:0]; end
		else if (vs_cnt > 1) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
