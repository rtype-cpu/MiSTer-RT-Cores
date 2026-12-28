//============================================================================
//  Flipper Jack board, video timing
//
//  The program sets the HD6845S to 49 characters (392 dots at 6 MHz) and 32
//  rows of 8 lines: 15.306 kHz and 59.79 Hz, 256 x 192 dots on a monitor turned
//  on its side. It never changes these sizes, so they are fixed here. The
//  registers that it does change while running are kept in the board file.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-391, picture is 0-255
	output reg [7:0] v = 0,    // 0-255, picture is 0-191

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_TOTAL  = 9'd392;

// The CRTC's own horizontal pulse starts right after the picture and lasts 20 us.
// That is not a pulse a 15 kHz monitor could centre, so the output has a normal one
// of 4.7 us which centres the picture. The vertical pulse is where the CRTC has it.
localparam [8:0] HS_START = 9'd306;
localparam [8:0] HS_LEN   = 9'd28;
localparam [7:0] VS_START = 8'd200;
localparam [7:0] VS_LEN   = 8'd6;

assign hblank = h[8];
assign vblank = &v[7:6];

// moving the sync later moves the picture earlier on the screen
// (a new position waits for the start of a picture, so no pulse is cut or doubled)
reg  [3:0] h_pos = 0, v_pos = 0;
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [7:0] vs_start = VS_START - {{4{v_pos[3]}}, v_pos};

always @(posedge clk) if (ce_pix) begin
	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= v + 1'd1;
		if (&v) {h_pos, v_pos} <= {h_adj, v_adj};
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
