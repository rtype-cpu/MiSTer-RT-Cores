//============================================================================
//  YM2149 sound chip with its three outputs tied together
//
//  "ce" is the clock after the divider of pin 26. The chip drives a common
//  load, so the channels are not simply added: the output is a divider of the
//  sum of the channel conductances against the load. Resistances as measured
//  by the MAME project (r_up 630, r_down 801 ohms).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ym2149 #(parameter RLOAD = 1000)
(
	input             clk,
	input             ce,
	input             reset,

	input             wr_addr,     // one clk long
	input             wr_data,
	input       [7:0] din,
	output reg  [7:0] dout,

	input       [7:0] port_a,
	input       [7:0] port_b,

	output reg [15:0] level        // 0-FFFF: the voltage at the load, from 0 to 5 V
);

reg [7:0] r[0:15];
reg [3:0] sel = 0;
reg       sel_ok = 1;            // bits 7-4 of the address have to be 0
reg       env_start = 0;

integer i;
always @(posedge clk) begin
	env_start <= 0;
	if (wr_addr) begin sel <= din[3:0]; sel_ok <= !din[7:4]; end
	if (wr_data && sel_ok) begin
		r[sel] <= din;
		if (sel == 13) env_start <= 1;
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
		if ({1'b0, cnt[c]} + 1'd1 >= {1'b0, per[c]}) begin cnt[c] <= 0; tone[c] <= ~tone[c]; end
		else cnt[c] <= cnt[c] + 1'd1;
	end
	if (ce16) begin
		if ({1'b0, ncnt} + 1'd1 >= {1'b0, r[6][4:0]}) begin ncnt <= 0; lfsr <= {lfsr[0] ^ lfsr[3], lfsr[16:1]}; end
		else ncnt <= ncnt + 1'd1;
	end
	if (reset) begin cnt[0] <= 0; cnt[1] <= 0; cnt[2] <= 0; tone <= 0; ncnt <= 0; lfsr <= 1; end
end

////////////////////   ENVELOPE   ////////////////////

// 32 steps, each 8 x period clocks long
reg [15:0] ecnt = 0;
reg  [4:0] estep = 0;
reg        attack = 0, hold = 0;
wire [3:0] shape = r[13][3:0];
wire [4:0] env   = estep ^ {5{attack}};

always @(posedge clk) begin
	if (ce8) begin
		if ({1'b0, ecnt} + 1'd1 >= {1'b0, r[12], r[11]}) begin
			ecnt <= 0;
			if (!hold) begin
				if (estep != 0) estep <= estep - 1'd1;
				else if (!shape[3]) begin hold <= 1; attack <= 0; end
				else if (shape[0]) begin hold <= 1; attack <= attack ^ shape[1]; end
				else begin estep <= 5'd31; attack <= attack ^ shape[1]; end
			end
		end
		else ecnt <= ecnt + 1'd1;
	end
	if (env_start) begin ecnt <= 0; estep <= 5'd31; attack <= shape[2]; hold <= 0; end
end

////////////////////   OUTPUT   ////////////////////

// conductance of a channel in units of 2.5 microsiemens
function [10:0] cond(input [4:0] n);
	case (n)
		0:  cond = 4; 1:  cond = 6; 2:  cond = 8; 3:  cond = 11;
		4:  cond = 12;  5:  cond = 15; 6:  cond = 16; 7:  cond = 19;
		8:  cond = 22;  9:  cond = 25; 10: cond = 29; 11: cond = 32;
		12: cond = 38;  13: cond = 45;  14: cond = 51;  15: cond = 59;
		16: cond = 70;   17: cond = 84;  18: cond = 98;  19: cond = 114;
		20: cond = 138;   21: cond = 166;  22: cond = 196;  23: cond = 230;
		24: cond = 286;   25: cond = 356;  26: cond = 432;   27: cond = 525;
		28: cond = 692;    29: cond = 913;   30: cond = 1205;   31: cond = 1594;
	endcase
endfunction

wire [2:0] on = (tone | r[7][2:0]) & ({3{lfsr[0]}} | r[7][5:3]);
wire [4:0] la = !on[0] ? {4'd0, ~r[8][4]}  : r[8][4]  ? env : {r[8][3:0], 1'b1};
wire [4:0] lb = !on[1] ? {4'd0, ~r[9][4]}  : r[9][4]  ? env : {r[9][3:0], 1'b1};
wire [4:0] lc = !on[2] ? {4'd0, ~r[10][4]} : r[10][4] ? env : {r[10][3:0], 1'b1};

// up to 3 x 1594 = 4782 units
localparam integer UP   = 3 * 400000 / 630;
localparam integer DOWN = 3 * 400000 / 801 + 400000 / RLOAD;
reg [15:0] divider[0:4799];
integer k;
initial for (k = 0; k < 4800; k = k + 1) divider[k] = 65535 * (k + UP) / (k + UP + DOWN);

reg [10:0] ga, gb, gc;
reg [12:0] g;
always @(posedge clk) begin
	ga <= cond(la); gb <= cond(lb); gc <= cond(lc);
	g  <= ga + gb + gc;
	level <= divider[g];
end

endmodule
