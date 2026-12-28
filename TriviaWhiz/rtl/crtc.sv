//============================================================================
//  MC6845 CRT controller, the parts this board uses: programmable timing and
//  start address. No cursor, light pen or
//  interlace. Horizontal sync (registers 2 and 3) is made elsewhere.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module crtc
(
	input             clk,
	input             ce_char,     // once for each character, 8 dots
	input             init,        // reset: the program's own values, so the picture is steady before it sets them

	input             longer,      // every line is 2 characters longer than the program says

	input             wr,          // one clk long
	input             rs,          // 0 register number, 1 value
	input       [7:0] din,

	output     [13:0] ma,
	output      [4:0] ra,
	output            hde,
	output            vde,
	output            vs,
	output reg  [8:0] line = 0,    // lines since the picture started
	output reg  [7:0] hcc = 0      // character in the line
);

reg [4:0] idx = 0;
reg [7:0] r0 = 8'd76, r1 = 8'd64;
reg [6:0] r4 = 7'd32, r6 = 7'd32, r7 = 7'd33;
reg [4:0] r5 = 5'd4, r9 = 5'd7;
reg [5:0] r12 = 0;
reg [7:0] r13 = 0;

always @(posedge clk) begin
	if (init) begin
		{r0, r1} <= {8'd76, 8'd64};
		{r4, r5, r6, r7} <= {7'd32, 5'd4, 7'd32, 7'd33};
		r9 <= 5'd7; r12 <= 0; r13 <= 0; idx <= 0;
	end
	else if (wr) begin
		if (!rs) idx <= din[4:0];
		else case (idx)
			0:  r0  <= din;
			1:  r1  <= din;
			4:  r4  <= din[6:0];
			5:  r5  <= din[4:0];
			6:  r6  <= din[6:0];
			7:  r7  <= din[6:0];
			9:  r9  <= din[4:0];
			12: r12 <= din[5:0];
			13: r13 <= din;
			default: ;
		endcase
	end
end

reg  [4:0] rac = 0;            // line in the row
reg  [6:0] row = 0;
reg        adj = 0;            // extra lines after the last row
reg [13:0] mac = 0, row_ma = 0;
reg  [3:0] vsc = 0;
reg        vs_r = 0, hde_r = 1, vde_r = 1;

wire       row_end   = rac == r9;
wire       last_line = adj ? (rac + 1'd1 == r5) : (row_end && row == r4 && r5 == 0);
wire [6:0] next_row  = row + 1'd1;

always @(posedge clk) if (ce_char) begin
	hcc <= hcc + 1'd1;
	mac <= mac + 1'd1;
	if (hcc + 1'd1 == r1) hde_r <= 0;

	if (hcc == (longer ? r0 + 8'd2 : r0)) begin
		hcc  <= 0;
		hde_r <= 1;
		mac  <= row_ma;
		line <= line + 1'd1;
		rac  <= rac + 1'd1;
		if (vs_r) begin                    // always 16 lines long
			vsc <= vsc + 1'd1;
			if (&vsc) vs_r <= 0;
		end
		if (last_line) begin
			rac <= 0; row <= 0; adj <= 0; line <= 0; vde_r <= 1;
			row_ma <= {r12, r13};
			mac    <= {r12, r13};
			if (r7 == 0) begin vs_r <= 1; vsc <= 0; end
		end
		else if (!adj && row_end) begin    // the row counter also moves on into the extra lines
			rac <= 0;
			row <= next_row;
			if (row == r4) adj <= 1;
			row_ma <= row_ma + r1;
			mac    <= row_ma + r1;
			if (next_row == r6) vde_r <= 0;
			if (next_row == r7) begin vs_r <= 1; vsc <= 0; end
		end
	end
end

assign ma  = mac;
assign ra  = rac;
assign hde = hde_r;
assign vde = vde_r;
assign vs  = vs_r;

endmodule
