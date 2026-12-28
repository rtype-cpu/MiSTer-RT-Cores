//============================================================================
//  HD46505SP (6845) picture controller, the part of it this board uses:
//  no interlace, cursor or light pen. The upper half of register 3 sets the
//  length of the vertical sync pulse, as on the S type.
//
//  char is one pulse per character. The registers start with the values the
//  game writes, so that the monitor has sync while the ROMs load.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module crtc6845
(
	input             clk,
	input             char_en,
	input             cen,        // end of a CPU cycle
	input             wr,
	input             rs,
	input       [7:0] din,

	output reg  [7:0] hcc = 0,    // character in the line
	output reg  [8:0] line = 0,   // line in the picture
	output            de,
	output     [13:0] ma,
	output      [4:0] ra,
	output      [7:0] hs_pos,
	output      [3:0] hs_len,
	output      [8:0] vs_pos,
	output      [3:0] vs_len,
	output            last_char,
	output            last_line
);

reg [7:0] r0 = 8'd44, r1 = 8'd32, r2 = 8'd37, r3 = 8'h83;
reg [6:0] r4 = 7'd31, r6 = 7'd28, r7 = 7'd29;
reg [4:0] r5 = 5'd20, r9 = 5'd7;
reg [13:0] start = 14'h0080;
reg [4:0] sel = 0;

always @(posedge clk) if (cen & wr) begin
	if (!rs) sel <= din[4:0];
	else case (sel)
		0: r0 <= din;
		1: r1 <= din;
		2: r2 <= din;
		3: r3 <= din;
		4: r4 <= din[6:0];
		5: r5 <= din[4:0];
		6: r6 <= din[6:0];
		7: r7 <= din[6:0];
		9: r9 <= din[4:0];
		12: start[13:8] <= din[5:0];
		13: start[7:0] <= din;
		default: ;
	endcase
end

reg [4:0]  ras = 0;               // line of the character row
reg [6:0]  row = 0;
reg        adj = 0;               // the extra lines at the end
reg [13:0] ma_row = 14'h0080;

assign last_char = hcc == r0;
wire   row_end   = ras == r9;
wire   to_adj    = !adj && row_end && row == r4 && r5 != 0;
assign last_line = adj ? ras + 5'd1 == r5 : (row_end && row == r4 && r5 == 0);

assign de = hcc < r1 && row < r6 && !adj;
assign ma = ma_row + {6'd0, hcc};
assign ra = ras;
assign hs_pos = r2;
assign hs_len = r3[3:0];
assign vs_pos = {r7[5:0], 3'd0};  // rows have 8 lines
assign vs_len = r3[7:4];

always @(posedge clk) if (char_en) begin
	hcc <= last_char ? 8'd0 : hcc + 8'd1;
	if (last_char) begin
		if (last_line) begin
			ras <= 0; row <= 0; adj <= 0; line <= 0; ma_row <= start;
		end
		else begin
			line <= line + 9'd1;
			if (to_adj) begin adj <= 1; ras <= 0; end
			else if (row_end && !adj) begin ras <= 0; row <= row + 7'd1; ma_row <= ma_row + {6'd0, r1}; end
			else ras <= ras + 5'd1;
		end
	end
end

endmodule
