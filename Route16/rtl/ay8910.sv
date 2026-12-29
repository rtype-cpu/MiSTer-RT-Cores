//============================================================================
//  AY-3-8910 sound chip
//
//  "ce" is the clock of the chip. The outputs are the 4-bit levels of the three
//  channels; the analogue side belongs to the board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ay8910
(
	input            clk,
	input            ce,
	input            reset,

	input            wr_addr,     // one clk long
	input            wr_data,
	input      [7:0] din,
	output reg [7:0] dout,

	input      [7:0] port_a,
	input      [7:0] port_b,

	output     [7:0] ioa,         // what port A drives, 1 where it is an input

	output reg [3:0] lev_a,
	output reg [3:0] lev_b,
	output reg [3:0] lev_c
);

reg [7:0] r[0:15];
assign ioa = r[7][6] ? r[14] : 8'hFF;
reg [3:0] sel = 0;
reg       sel_ok = 1;            // bits 7-4 of the address have to be 0
reg       env_start = 0;

integer i;
always @(posedge clk) begin
	env_start <= 0;
	if (wr_addr) begin sel <= din[3:0]; sel_ok <= !din[7:4]; end
	if (wr_data && sel_ok) begin
		case (sel)
			1, 3, 5:         r[sel] <= {4'd0, din[3:0]};
			6, 8, 9, 10:     r[sel] <= {3'd0, din[4:0]};
			13:              begin r[sel] <= {4'd0, din[3:0]}; env_start <= 1; end
			default:         r[sel] <= din;
		endcase
	end
	if (reset) begin
		for (i = 0; i < 16; i = i + 1) r[i] <= 0;
		sel <= 0; sel_ok <= 1; env_start <= 1;
	end
end

always_comb begin
	case (sel)
		14:      dout = r[7][6] ? (r[14] & port_a) : port_a;
		15:      dout = r[7][7] ? (r[15] & port_b) : port_b;
		default: dout = r[sel];
	endcase
	if (!sel_ok) dout = 8'hFF;
end

////////////////////   TONE AND NOISE   ////////////////////

reg  [3:0] div = 0;
wire       ce8  = ce && (div[2:0] == 0);
wire       ce16 = ce && (div == 0);
always @(posedge clk) if (reset) div <= 0; else if (ce) div <= div + 1'd1;

wire [11:0] per[0:2];
assign per[0] = {r[1][3:0], r[0]};
assign per[1] = {r[3][3:0], r[2]};
assign per[2] = {r[5][3:0], r[4]};

reg [11:0] cnt[0:2];
reg  [2:0] tone = 0;
reg  [4:0] ncnt = 0;
reg [16:0] lfsr = 1;

integer c;
always @(posedge clk) begin
	if (ce8) for (c = 0; c < 3; c = c + 1) begin
		if (cnt[c] + 1'd1 >= per[c]) begin cnt[c] <= 0; tone[c] <= ~tone[c]; end
		else cnt[c] <= cnt[c] + 1'd1;
	end
	if (ce16) begin
		if (ncnt + 1'd1 >= r[6][4:0]) begin ncnt <= 0; lfsr <= {lfsr[0] ^ lfsr[3], lfsr[16:1]}; end
		else ncnt <= ncnt + 1'd1;
	end
	if (reset) begin cnt[0] <= 0; cnt[1] <= 0; cnt[2] <= 0; tone <= 0; ncnt <= 0; lfsr <= 1; end
end

////////////////////   ENVELOPE   ////////////////////

// 16 steps, each 16 x period clocks long
reg [15:0] ecnt = 0;
reg  [3:0] estep = 0;
reg        attack = 0, hold = 0;
wire [3:0] shape = r[13][3:0];
wire [3:0] env   = estep ^ {4{attack}};

always @(posedge clk) begin
	if (ce16) begin
		if ({1'b0, ecnt} + 1'd1 >= {1'b0, r[12], r[11]}) begin
			ecnt <= 0;
			if (!hold) begin
				if (estep != 0) estep <= estep - 1'd1;
				else if (!shape[3]) begin hold <= 1; attack <= 0; end
				else if (shape[0]) begin hold <= 1; attack <= attack ^ shape[1]; end
				else begin estep <= 4'd15; attack <= attack ^ shape[1]; end
			end
		end
		else ecnt <= ecnt + 1'd1;
	end
	if (env_start) begin ecnt <= 0; estep <= 4'd15; attack <= shape[2]; hold <= 0; end
end

////////////////////   LEVELS   ////////////////////

wire [2:0] on = (tone | r[7][2:0]) & ({3{lfsr[0]}} | r[7][5:3]);
always @(posedge clk) begin
	lev_a <= !on[0] ? 4'd0 : r[8][4]  ? env : r[8][3:0];
	lev_b <= !on[1] ? 4'd0 : r[9][4]  ? env : r[9][3:0];
	lev_c <= !on[2] ? 4'd0 : r[10][4] ? env : r[10][3:0];
end

endmodule
