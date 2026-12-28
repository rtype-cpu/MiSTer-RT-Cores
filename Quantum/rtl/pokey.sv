//============================================================================
//  POKEY (C012294): four tone channels, noise, eight paddle inputs
//
//  Only what a board without keyboard, serial port and interrupt line uses.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pokey
(
	input             clk,
	input             ce,       // once for each clock of the chip
	input             reset,
	input             cs,
	input             we,       // taken at ce
	input       [3:0] addr,
	input       [7:0] din,
	output reg  [7:0] dout,
	input       [7:0] pot,      // 1: line held at ground, never charged

	output     [10:0] audio     // sum of the four channels' output currents
);

reg [7:0] audf[4], audc[4];
reg [7:0] audctl, skctl;

wire run = |skctl[1:0];

//////////////////   dividers and noise   //////////////////

reg  [4:0] div28;
reg  [6:0] div114;
wire       t28  = run && div28  == 27;
wire       t114 = run && div114 == 113;
wire       base = audctl[0] ? t114 : t28;

reg  [3:0] p4;
reg  [4:0] p5;
reg  [8:0] p9;
reg [16:0] p17;

function [3:0]  next4 (input  [3:0] v); next4  = {v[2:0], ~(v[2] ^ v[3])}; endfunction
function [4:0]  next5 (input  [4:0] v); next5  = {v[3:0], ~(v[2] ^ v[4])}; endfunction
function [8:0]  next9 (input  [8:0] v); next9  = {v[0] ^ v[5], v[8:1]}; endfunction
function [16:0] next17(input [16:0] v); next17 = {v[0], v[16:9], v[8] ^ v[13], v[7:1]}; endfunction

localparam [3:0]  P4_0  = 4'd1;
localparam [4:0]  P5_0  = 5'd1;
localparam [8:0]  P9_0  = 9'h0FF;
localparam [16:0] P17_0 = 17'h1FF7F;

wire  [3:0] n4  = run ? next4(p4)   : P4_0;
wire  [4:0] n5  = run ? next5(p5)   : P5_0;
wire  [8:0] n9  = run ? next9(p9)   : P9_0;
wire [16:0] n17 = run ? next17(p17) : P17_0;

//////////////////   channels   //////////////////

reg [7:0] cnt[4];
reg [2:0] bor[4];           // the borrow takes some clocks to arrive
reg [3:0] out;
reg [1:0] hold;             // high pass filters of channels 1 and 2

reg [7:0] c[4];
reg [2:0] b[4];
reg [3:0] o, hit;
reg [1:0] h;

function        ovf(input [7:0] v, input [2:0] w); ovf = (v == 8'hFF) && (w == 0); endfunction

wire wr     = ce & cs & we;
wire stimer = wr && addr == 9;

wire noise = audctl[7] ? n9[0] : n17[0];
function tone(input old, input [7:0] ctl, input poly5, input poly4, input nse);
	tone = (ctl[7] | poly5) ? (ctl[5] ? ~old : ctl[6] ? poly4 : nse) : old;
endfunction

reg reset_l = 1;                // reset may be shorter than a clock of the chip
integer i;
// one step of all channels; c, b, o, h and hit only carry values inside of it
always @(posedge clk) if (ce) begin
	for (i = 0; i < 4; i = i + 1) begin c[i] = cnt[i]; b[i] = bor[i]; end
	o = out; h = hold; hit = 0;

	// clocks of the channels
	if (run && (audctl[6] | base)) begin
		if (ovf(c[0], b[0])) b[0] = audctl[6] ? (audctl[4] ? 3'd7 : 3'd4) : 3'd1;
		c[0] = c[0] + 1'd1;
	end
	if (run && (audctl[5] | base)) begin
		if (ovf(c[2], b[2])) b[2] = audctl[5] ? (audctl[3] ? 3'd7 : 3'd4) : 3'd1;
		c[2] = c[2] + 1'd1;
	end
	if (base & ~audctl[4]) begin if (ovf(c[1], b[1])) b[1] = 3'd1; c[1] = c[1] + 1'd1; end
	if (base & ~audctl[3]) begin if (ovf(c[3], b[3])) b[3] = 3'd1; c[3] = c[3] + 1'd1; end

	// channel 3, 4, 1, 2: end of count
	if (b[2] != 0) begin b[2] = b[2] - 1'd1; hit[2] = b[2] == 0; end
	if (hit[2]) begin
		if (audctl[3]) begin if (ovf(c[3], b[3])) b[3] = 3'd1; c[3] = c[3] + 1'd1; end
		else begin c[2] = ~audf[2]; b[2] = 0; end
		o[2] = tone(o[2], audc[2], n5[0], n4[0], noise);
		h[0] = audctl[2] ? o[0] : 1'b1;
	end
	if (b[3] != 0) begin b[3] = b[3] - 1'd1; hit[3] = b[3] == 0; end
	if (hit[3]) begin
		if (audctl[3]) begin c[2] = ~audf[2]; b[2] = 0; end
		c[3] = ~audf[3]; b[3] = 0;
		o[3] = tone(o[3], audc[3], n5[0], n4[0], noise);
		h[1] = audctl[1] ? o[1] : 1'b1;
	end
	if (skctl[3] && b[1] == 1) begin c[0] = ~audf[0]; b[0] = 0; end
	if (b[0] != 0) begin b[0] = b[0] - 1'd1; hit[0] = b[0] == 0; end
	if (hit[0]) begin
		if (audctl[4]) begin if (ovf(c[1], b[1])) b[1] = 3'd1; c[1] = c[1] + 1'd1; end
		else begin c[0] = ~audf[0]; b[0] = 0; end
		o[0] = tone(o[0], audc[0], n5[0], n4[0], noise);
	end
	if (b[1] != 0) begin b[1] = b[1] - 1'd1; hit[1] = b[1] == 0; end
	if (hit[1]) begin
		if (audctl[4]) begin c[0] = ~audf[0]; b[0] = 0; end
		c[1] = ~audf[1]; b[1] = 0;
		o[1] = tone(o[1], audc[1], n5[0], n4[0], noise);
	end

	if (stimer) begin
		for (i = 0; i < 4; i = i + 1) begin c[i] = ~audf[i]; b[i] = 0; end
		o = 0; h = 2'b11;
	end
	if (reset_l) begin
		for (i = 0; i < 4; i = i + 1) begin c[i] = 0; b[i] = 0; end
		o = 0; h = 2'b11;
	end
	for (i = 0; i < 4; i = i + 1) begin cnt[i] <= c[i]; bor[i] <= b[i]; end
	out <= o; hold <= h;
end

always @(posedge clk) if (reset) reset_l <= 1; else if (ce) reset_l <= 0;

//////////////////   registers   //////////////////

reg [7:0] potcnt, potdone;
reg [7:0] potval[8];
wire      potstep = run && (t114 | skctl[2]) && potcnt != 228;

integer k;
always @(posedge clk) begin
	if (ce) begin
		p4 <= n4; p5 <= n5; p9 <= n9; p17 <= n17;
		if (!run) begin div28 <= 0; div114 <= 0; end
		else begin
			div28  <= t28  ? 5'd0 : div28  + 1'd1;
			div114 <= t114 ? 7'd0 : div114 + 1'd1;
		end

		// paddles: a line that isn't held at ground is charged at once
		if (potstep) potcnt <= potcnt + 1'd1;
		for (k = 0; k < 8; k = k + 1)
			if (!potdone[k]) begin
				if (!pot[k]) potdone[k] <= 1;
				else if (potstep && potcnt == 227) begin potdone[k] <= 1; potval[k] <= 228; end
			end

		if (wr) case (addr)
			0, 2, 4, 6: audf[addr[2:1]] <= din;
			1, 3, 5, 7: audc[addr[2:1]] <= din;
			8:  audctl <= din;
			11: if (run) begin potcnt <= 0; potdone <= 0; for (k = 0; k < 8; k = k + 1) potval[k] <= 0; end
			15: skctl <= din;
			default:;
		endcase
	end
	if (reset) begin
		for (k = 0; k < 4; k = k + 1) begin audf[k] <= 0; audc[k] <= 8'hB0; end
		for (k = 0; k < 8; k = k + 1) potval[k] <= 0;
		audctl <= 0; skctl <= 0;
		div28 <= 0; div114 <= 0; potcnt <= 0; potdone <= 0;
		p4 <= P4_0; p5 <= P5_0; p9 <= P9_0; p17 <= P17_0;
	end
end

always @*
	casez (addr)
		4'b0???: dout = potdone[addr[2:0]] ? potval[addr[2:0]] : potcnt;
		4'h8:    dout = run ? ~potdone : potdone;
		4'h9:    dout = 8'h09;
		4'hA:    dout = audctl[7] ? p9[7:0] : p17[15:8];
		4'hE:    dout = 8'hF7;
		default: dout = 8'hFF;
	endcase

//////////////////   output   //////////////////

// measured resistances of the four volume bits: 90k, 26.5k, 8.05k, 3.4k
function [8:0] level(input [7:0] ctl, input on);
	level = (on | ctl[4]) ? (ctl[0] ? 9'd11 : 9'd0) + (ctl[1] ? 9'd38 : 9'd0) + (ctl[2] ? 9'd124 : 9'd0) + (ctl[3] ? 9'd294 : 9'd0) : 9'd0;
endfunction

reg [8:0] l0, l1, l2, l3;
always @(posedge clk) begin
	l0 <= level(audc[0], out[0] ^ hold[0]);
	l1 <= level(audc[1], out[1] ^ hold[1]);
	l2 <= level(audc[2], out[2]);
	l3 <= level(audc[3], out[3]);
end
assign audio = l0 + l1 + l2 + l3;

endmodule
