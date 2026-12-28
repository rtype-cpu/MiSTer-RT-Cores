//============================================================================
//  Merlin's Money Maze: beam counters, sync and blanking
//
//  From the counters of the Konami GX555 main board: 6.144 MHz dots, 384 dots
//  and 264 lines, so 16.000 kHz and 60.606 Hz. The dot counter of the board runs
//  from 128 to 511, its line counter from 248 to 511 and steps at the start of
//  the line sync. Sync is 32 dots and 8 lines long.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter AS_MAME = 0)   // simulation: 1024 dots more in each picture, 60 Hz as in MAME
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,     // signed, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383, the picture is shown 10 dots after its memory is read
	output reg [8:0] v = 9'd240,// 0-263, picture is 16-239
	output           line_start,
	output           irq_line,  // line 240, one clock
	output           nmi_line,  // every 32 lines, one clock

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS = 9'd305, HL = 9'd32;
localparam [8:0] VS = 9'd256, VL = 9'd8;

// A new position is taken over in the middle of the picture, away from both syncs,
// so that no sync is ever cut or doubled.
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && v == 9'd128 && h == 9'd100) begin ha <= h_adj; va <= v_adj; end

wire [8:0] hs_start = HS - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_first = VS - {{5{va[3]}}, va};
wire [8:0] vs_last  = vs_first + VL;                       // may lie behind the last line
wire       vs_now   = (v >= vs_first && v < vs_last) || (vs_last > 9'd264 && v < vs_last - 9'd264);

reg [10:0] extra = 0;
wire       hold = (AS_MAME != 0) && v == 9'd250 && h == 9'd370 && !extra[10];

assign line_start = ce_pix && !hold && h == 9'd383;

// Bit 4 of the line counter (16V) starts the NMI when it rises: lines 16, 48 .. 240.
// Bit 4 is 1 on both sides of the jump from 511 to 248, so nothing starts there.
assign irq_line = line_start && v == 9'd239;
assign nmi_line = (AS_MAME != 0) ? (ce_pix && v == 9'd259 && h == 9'd278) : (line_start && v[4:0] == 5'd15 && !v[8]);

always @(posedge clk) if (ce_pix) begin
	extra <= hold ? extra + 1'd1 : 11'd0;
	if (!hold) begin
		h <= (h == 9'd383) ? 9'd0 : h + 1'd1;
		if (h == 9'd383) v <= (v == 9'd263) ? 9'd0 : v + 1'd1;
	end
	hblank <= !(h >= 9'd9 && h < 9'd265);
	if (h == 0) vblank <= (v < 9'd16) || (v >= 9'd240);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= vs_now;
end

endmodule
