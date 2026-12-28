//============================================================================
//  Signetics 2636 PVI, the parts these boards use: four objects with their
//  repeats, the status registers and the tone generator.
//
//  Not here: background grid, score digits, analogue inputs, interrupt.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// FIRST: number of the first line after the vertical reset, for flip
// Y0: taken from the vertical positions (for comparing with MAME; smaller ones never appear)
module s2636 #(parameter VRLE = 1, FIRST = 3, Y0 = 0)
(
	input            clk,
	input            reset,

	input      [7:0] addr,
	input      [7:0] din,
	output     [7:0] dout,         // valid one clk after addr
	input            wr,           // one clk long
	input            rd,           // one clk long, clears the status registers

	input            vrst,         // vertical reset
	input            line_prep,    // one clk, between two lines: get the next one ready
	input            first,        // the next one is the first after the vertical reset
	input            line_off,     // the next one is not drawn
	input            flip,         // added: the lines come in the other order
	input      [8:0] line,         // number of the next line, for flip

	input      [8:0] px,           // horizontal position in clocks of this chip
	input            ce,           // px is part of the picture: look for collisions
	output reg       drawn,        // one clk after px
	output reg [2:0] color,

	output reg       tone
);

// ---------------------------------------------------------------- registers

wire [7:0] a = (addr[7:6] == 2'b11) ? {4'hC, addr[3:0]} : addr;

reg [7:0] mem_q;
reg [7:0] shape_a, shape_q;
reg [7:0] mem[0:255];
always @(posedge clk) begin
	if (wr) mem[a] <= din;
	mem_q <= mem[a];
end
always @(posedge clk) shape_q <= mem[shape_a];

reg [7:0] hc[0:3], hcb[0:3], vc[0:3], vcb[0:3];
reg [7:0] size, col12, col34, period;
wire [1:0] obj = a[6] ? 2'd3 : a[5:4];
always @(posedge clk) if (wr) begin
	if (!a[7] && (a[6:4] <= 3'd2 || a[6:4] == 3'd4)) case (a[3:0])
		4'hA: hc[obj]  <= din;
		4'hB: hcb[obj] <= din;
		4'hC: vc[obj]  <= din;
		4'hD: vcb[obj] <= din;
		default: ;
	endcase
	case (a)
		8'hC0: size   <= din;
		8'hC1: col12  <= din;
		8'hC2: col34  <= din;
		8'hC7: period <= din;
		default: ;
	endcase
end

reg [7:0] stat_bg;                 // CA: bits 3-0 object 1-4 complete
reg [6:0] stat_obj;                // CB: vertical reset, 1/2 1/3 1/4 2/3 2/4 3/4
reg [1:0] sel;
always @(posedge clk) sel <= {a == 8'hCB, a == 8'hCA};
assign dout = sel[1] ? {1'b0, stat_obj} : sel[0] ? stat_bg : mem_q;

// ---------------------------------------------------------------- lines

reg [8:0] cnt[0:3];
reg [3:0] disp, dup, act;
reg [7:0] x0[0:3], shape[0:3];
reg [1:0] scale[0:3];
reg [3:0] row[0:3];
reg [3:0] complete;
reg [3:0] step;

// The chip counts lines downwards on the screen. For the turned picture all
// lines up to the wanted one are counted again before each line.
reg        seek;
reg  [8:0] seek_line;
wire       count  = seek | (line_prep & ~flip);
wire       start  = seek ? (seek_line == FIRST[8:0]) : first;
wire       target = seek ? (seek_line == line) : 1'b1;
always @(posedge clk) begin
	if (line_prep) begin seek <= flip & ~line_off; seek_line <= FIRST[8:0]; end
	else if (seek) begin
		seek_line <= seek_line + 9'd1;
		if (target) seek <= 0;
	end
end

wire [8:0] cnt_a[0:3];
wire [8:0] cnt_b[0:3];
wire [3:0] show, use_dup;
genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : obj_line
	wire [8:0] c = start ? ((vc[g] < Y0[7:0]) ? 9'd511 : {1'b0, vc[g]} - Y0[8:0]) : cnt[g];
	assign show[g]    = (c == 0) | (~start & disp[g]);
	assign use_dup[g] = ~start & dup[g];
	assign cnt_a[g]   = (c == 0) ? 9'd80 : c;
	assign cnt_b[g]   = show[g] ? cnt_a[g] - (9'd8 >> size[2*g +: 2]) : c - 9'd1;
end endgenerate

wire [7:0] base_a[0:3];
assign base_a[0] = 8'h00;
assign base_a[1] = 8'h10;
assign base_a[2] = 8'h20;
assign base_a[3] = 8'h40;

wire [3:0] step_1 = step - 4'd1;
wire [1:0] fetch = step_1[2:1];
reg  [1:0] fetch_q;
reg        vrst_old;
integer i;
always @(posedge clk) begin
	complete <= 0;
	if (line_prep) act <= 0;
	if (count) begin
		for (i = 0; i < 4; i = i + 1) begin                // the lines that are not drawn count too
			act[i]   <= show[i] & (seek | ~line_off);
			x0[i]    <= use_dup[i] ? hcb[i] : hc[i];
			scale[i] <= size[2*i +: 2];
			row[i]   <= 4'd9 - cnt_b[i][6:3];
			if (show[i] && cnt_b[i] == 0) begin
				cnt[i]  <= 9'd1 + vcb[i];
				disp[i] <= 0;
				dup[i]  <= 1;
				complete[3 - i] <= target;
			end
			else begin
				cnt[i]  <= cnt_b[i];
				disp[i] <= show[i];
				dup[i]  <= use_dup[i];
			end
		end
	end

	// Then the four pattern bytes, two clocks each. A byte is back two clocks
	// after its address.
	if (count & target) step <= 4'd1;
	else if (step != 0) step <= (step == 4'd10) ? 4'd0 : step + 4'd1;
	fetch_q <= fetch;
	shape_a <= base_a[fetch] + {4'd0, row[fetch]};
	if (step >= 4'd3 && step <= 4'd9) shape[fetch_q] <= shape_q;
end

// ---------------------------------------------------------------- dots

wire [3:0] hit;
wire [2:0] ocol[0:3];
assign ocol[0] = col12[5:3];
assign ocol[1] = col12[2:0];
assign ocol[2] = col34[5:3];
assign ocol[3] = col34[2:0];
generate for (g = 0; g < 4; g = g + 1) begin : obj_dot
	wire [8:0] d = px - {1'b0, x0[g]};
	wire [8:0] s = d >> scale[g];
	assign hit[g] = act[g] && px >= {1'b0, x0[g]} && s < 9'd8 && shape[g][~s[2:0]];
end endgenerate

always @(posedge clk) begin
	drawn <= |hit;
	color <= ({3{hit[0]}} & ocol[0]) | ({3{hit[1]}} & ocol[1]) | ({3{hit[2]}} & ocol[2]) | ({3{hit[3]}} & ocol[3]);
end

always @(posedge clk) begin
	vrst_old <= vrst;
	if (rd && a == 8'hCA) stat_bg  <= 0;
	if (rd && a == 8'hCB) stat_obj <= 0;
	if (line_prep && first) begin stat_bg <= 0; stat_obj <= 0; end
	if (complete != 0) stat_bg[3:0] <= stat_bg[3:0] | complete;
	if (VRLE != 0 && vrst && !vrst_old) stat_obj[6] <= 1;
	if (ce) begin
		if (hit[0] & hit[1]) stat_obj[5] <= 1;
		if (hit[0] & hit[2]) stat_obj[4] <= 1;
		if (hit[0] & hit[3]) stat_obj[3] <= 1;
		if (hit[1] & hit[2]) stat_obj[2] <= 1;
		if (hit[1] & hit[3]) stat_obj[1] <= 1;
		if (hit[2] & hit[3]) stat_obj[0] <= 1;
	end
	if (reset) begin stat_bg <= 0; stat_obj <= 0; end
end

// ---------------------------------------------------------------- tone: half a wave is period + 1 lines

reg [7:0] tcnt;
always @(posedge clk) begin
	if (reset || period == 0) begin tcnt <= 0; tone <= 0; end
	else if (line_prep) begin
		if (tcnt == 0) begin tcnt <= period; tone <= ~tone; end
		else tcnt <= tcnt - 8'd1;
	end
end

endmodule
