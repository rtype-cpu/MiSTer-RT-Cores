// HD46505R CRT controller, the parts this board uses: programmable timing,
// start address, 16-line vertical sync. No cursor, light pen or interlace.
module crtc
(
	input             clk,
	input             reset,
	input             restart,   // simulation only: start the frame again, as MAME does when reprogrammed
	input             ce_char,   // one pulse at the end of each character time

	input             cs_w,      // register write, one clk
	input             rs,
	input       [7:0] din,

	output      [9:0] ma,
	output      [2:0] ra,
	output            de,
	output            vde,
	output            hs,
	output            vs,
	output reg  [8:0] line,      // raster line since the start of the frame
	output reg  [7:0] hcc,
	output            line_end,
	output            frame_end,
	output      [4:0] col0         // column number the current row starts at
);

reg [4:0] idx;
reg [7:0] r0, r1, r2;
reg [3:0] r3;
reg [6:0] r4, r6, r7;
reg [4:0] r5, r9;
reg [5:0] r12;
reg [7:0] r13;

always @(posedge clk) begin
	if (reset) begin
		// the program's own values, so the picture is stable before it writes them
		{r0,r1,r2,r3} <= {8'd44,8'd32,8'd34,4'd8};
		{r4,r5,r6,r7} <= {7'd33,5'd2,7'd28,7'd31};
		r9 <= 5'd7; r12 <= 0; r13 <= 0; idx <= 0;
	end
	else if (cs_w) begin
		if (!rs) idx <= din[4:0];
		else case (idx)
			0:  r0  <= din;
			1:  r1  <= din;
			2:  r2  <= din;
			3:  r3  <= din[3:0];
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

reg [4:0]  rac;
reg [6:0]  row;
reg        adj;
reg [13:0] mac, marow;
reg [3:0]  hsc;
reg [3:0]  vsc;
reg        hs_r, vs_r, hde, vde_r;

assign line_end  = (hcc == r0);
wire row_end     = (rac == r9);
wire last_line   = adj ? (rac + 1'd1 == r5) : (row_end && row == r4 && r5 == 0);
assign frame_end = line_end && last_line;

always @(posedge clk) begin
	if (reset | restart) begin
		hcc <= 0; rac <= 0; row <= 0; adj <= 0; mac <= 0; marow <= 0;
		hsc <= 0; vsc <= 0; hs_r <= 0; vs_r <= 0; hde <= 1; vde_r <= 1; line <= 0;
	end
	else if (ce_char) begin
		hcc <= hcc + 1'd1;
		mac <= mac + 1'd1;
		if (hcc + 1'd1 == r1) hde <= 0;
		if (hcc + 1'd1 == r2) begin hs_r <= 1; hsc <= r3; end
		else if (hs_r) begin
			hsc <= hsc - 1'd1;
			if (hsc == 1) hs_r <= 0;
		end

		if (line_end) begin
			hcc  <= 0;
			hde  <= 1;
			mac  <= marow;
			line <= line + 1'd1;
			rac  <= rac + 1'd1;
			if (vs_r) begin
				vsc <= vsc + 1'd1;
				if (&vsc) vs_r <= 0;
			end
			if (last_line) begin
				rac <= 0; row <= 0; adj <= 0; line <= 0; vde_r <= 1;
				marow <= {r12, r13};
				mac   <= {r12, r13};
				if (r7 == 0) begin vs_r <= 1; vsc <= 0; end
			end
			else if (!adj && row_end) begin
				rac <= 0;
				row <= row + 1'd1;
				if (row == r4) adj <= 1;
				marow <= marow + r1;
				mac   <= marow + r1;
				if (row + 1'd1 == r6) vde_r <= 0;
				if (row + 1'd1 == r7 && row != r4) begin vs_r <= 1; vsc <= 0; end
			end
		end
	end
end

assign col0 = marow[4:0];
assign ma  = mac[9:0];
assign ra  = rac[2:0];
assign de  = hde & vde_r;
assign vde = vde_r;
assign hs  = hs_r;
assign vs  = vs_r;

endmodule
