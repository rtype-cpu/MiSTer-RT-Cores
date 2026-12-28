//============================================================================
//  Ping-Pong King video timing
//
//  Pixel clock 6 MHz, 384 pixels per line, 256 lines: 15.625 kHz, 61.04 Hz.
//  The picture is 256 x 224 on a monitor turned on its side.
//
//  From the schematic of the next game on this main board (P0-003, custom chip
//  AQ-001): the lines are counted by two LS197 that are never reloaded, so there
//  are 256. Blanking starts at line 240 and ends at line 16, sync is 248-255.
//  The place of the horizontal sync comes from the custom chip and is a guess.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,          // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,          // signed, 1 line steps

	output reg [8:0] h = 0,          // 0-383, picture is 92-347
	output reg [7:0] v = 8'd200,     // 0-255, picture is 16-239
	output           line_end,
	output           irq_main,       // one clock, start of the blanking
	output           irq_sub,        // one clock, middle of the picture

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS_LEN = 9'd32;

assign line_end = ce_pix && (h == 9'd383);
assign hblank   = (h < 9'd92) || (h >= 9'd348);
assign vblank   = (v < 8'd16) || (v >= 8'd240);
assign irq_main = line_end && (v == 8'd239);
assign irq_sub  = line_end && (v == 8'd127);

// A new position is taken in steps of one per picture, far from both pulses, so
// that no pulse is ever cut, doubled or left out.
reg signed [3:0] h_now = 0, v_now = 0;
always @(posedge clk) if (ce_pix && h == 9'd200 && v == 8'd100) begin
	if      (h_now < $signed(h_adj)) h_now <= h_now + 1'd1;
	else if (h_now > $signed(h_adj)) h_now <= h_now - 1'd1;
	if      (v_now < $signed(v_adj)) v_now <= v_now + 1'd1;
	else if (v_now > $signed(v_adj)) v_now <= v_now - 1'd1;
end

// moving the sync later moves the picture earlier on the screen
wire signed [9:0] hs_raw = {1'b0, h} + {{5{h_now[3]}}, h_now, 1'b0};
wire        [9:0] hs_pos = hs_raw[9] ? hs_raw + 10'd384 : (hs_raw >= 10'sd384) ? hs_raw - 10'd384 : hs_raw;
wire        [7:0] vs_pos = v - 8'd248 + {{4{v_now[3]}}, v_now};

always @(posedge clk) if (ce_pix) begin
	h <= line_end ? 9'd0 : h + 1'd1;
	if (line_end) v <= v + 1'd1;
	hsync <= (hs_pos < HS_LEN);
	if (hs_pos == 0) vsync <= (vs_pos < 8'd8);
end

endmodule
