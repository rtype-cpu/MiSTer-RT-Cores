//============================================================================
//  Data East Astro Fighter video timing
//
//  From the CPU board schematic (Gremlin 800-3014). Pixel clock 5.2975 MHz
//  (10.595 MHz / 2). Counters 4H, 3K, 6E, 6F: 32 visible characters and 10
//  blank ones, 336 pixels, 15.77 kHz. Counters 6B, 6A, 4A: loaded with 08 for
//  the picture and with F1 for the blanking, so 248 + 15 = 263 lines, 59.95 Hz.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

// The picture rate is 59.95 Hz, from the schematic (Gremlin 800-3014); this differs from MAME,
// which has 280 lines and 56.3 Hz.
module video_timing
(
	input            clk,
	input            ce_pix,

	input            lines280,   // simulation only: 256 + 24 lines, all steps at h = 0

	input      [3:0] h_adj,      // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,      // signed, 1 line steps

	output reg [8:0] h = 0,      // 0-335, picture is 0-255
	output reg [7:0] v = 8'hF1,  // line counter: picture 08-FF, blanking F1-FF
	output reg       vblank = 1,

	output           hblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd256;
localparam [8:0] H_TOTAL   = 9'd336;

// 6F: the sync is on while 6E counts 12 and 13, characters 34 to 37.
localparam [8:0] HS_START  = 9'd272;
localparam [8:0] HS_LEN    = 9'd32;
// The lines are counted at the end of the sync.
wire [8:0] h_step = lines280 ? H_TOTAL - 1'd1 : HS_START + HS_LEN - 1'd1;

assign hblank = h >= H_VISIBLE;

wire [8:0] hs_start = HS_START - {{4{h_adj[3]}}, h_adj, 1'b0};

// 4L: the sync is on for the lines F1 to F7. Counted again here from the start of
// the blanking, so that the position can be moved in both directions.
localparam [8:0] V_TOTAL = 9'd263;
reg  [8:0] line = 0;
wire [8:0] vs_first = (v_adj[3] || v_adj == 0) ? 9'd0 - {{5{v_adj[3]}}, v_adj} : V_TOTAL - v_adj;
wire [8:0] vs_pos   = (line >= vs_first) ? line - vs_first : line + V_TOTAL - vs_first;

always @(posedge clk) if (ce_pix) begin
	h <= (h == H_TOTAL - 1'd1) ? 9'd0 : h + 1'd1;

	if (h == h_step) begin
		line <= line + 1'd1;
		v    <= v + 1'd1;
		if (v == 8'hFF) begin
			vblank <= ~vblank;
			if (vblank) v <= lines280 ? 8'h00 : 8'h08;
			else begin
				v    <= lines280 ? 8'hE8 : 8'hF1;
				line <= 0;
			end
		end
	end

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= vs_pos < 9'd7;
end

endmodule
