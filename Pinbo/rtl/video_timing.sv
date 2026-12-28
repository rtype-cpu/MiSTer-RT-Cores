//============================================================================
//  Video timing, 256 x 224 visible
//
//  Pinbo: 18 MHz / 3 dots, 384 x 264: 15.625 kHz, 59.19 Hz
//  Lasso: 11.289 MHz / 2 dots, 360 x 256: 15.68 kHz, 61.25 Hz
//  Neither is measured. They follow from the crystals, from the processor
//  clock (8 dots) and from the picture rates that were heard in the length of
//  the music (59 and 61 Hz).
//
//  Lasso's dot is 8.5 clocks of 48 MHz: 8 and 9 in turn.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            lasso,
	input            hold,          // for tests: the beam stands still
	input      [3:0] h_adj,         // signed, steps of 2 dots
	input      [3:0] v_adj,         // signed, lines
	output           ce_pix,        // last clock of a dot
	output reg [3:0] sub = 0,       // clock within the dot
	output reg [8:0] h = 0,         // 0-255 visible
	output reg [8:0] v = 9'd240,    // 16-239 visible
	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0,
	output           vbl_tick       // one clock, start of the vertical blanking
);

assign ce_pix = ~hold & sub >= ((lasso & h[0]) ? 4'd8 : 4'd7);
wire h_end = h >= (lasso ? 9'd359 : 9'd383);
wire v_end = v >= (lasso ? 9'd255 : 9'd263);
assign vbl_tick = ce_pix & h_end & (v == 9'd239);

// Taken over in the middle of the picture: every frame has one whole pulse
reg  [8:0] hs = 9'd292, vs = 9'd252;
reg  [1:0] vs_left = 0;            // lines of the pulse still to come

always @(posedge clk) begin
	if (!hold) sub <= ce_pix ? 4'd0 : sub + 1'd1;
	if (ce_pix) begin
		h <= h_end ? 9'd0 : h + 1'd1;
		if (h_end) v <= v_end ? 9'd0 : v + 1'd1;
		if (h == 9'd16 && v == 9'd128) begin
			hs <= (lasso ? 9'd281 : 9'd292) - {{4{h_adj[3]}}, h_adj, 1'b0};
			vs <= (lasso ? 9'd247 : 9'd252) - {{5{v_adj[3]}}, v_adj};
		end

		// one dot after h and v, like the picture
		hblank <= h[8];
		vblank <= v < 9'd16 || v > 9'd239;
		if (h == hs) begin
			hsync <= 1;
			vsync <= (v == vs) || (vs_left != 0);
			vs_left <= (v == vs) ? 2'd2 : (vs_left != 0) ? vs_left - 1'd1 : 2'd0;
		end
		if (h == hs + 9'd27) hsync <= 0;
	end
end

endmodule
