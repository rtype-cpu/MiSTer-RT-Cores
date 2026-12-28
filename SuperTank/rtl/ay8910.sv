//============================================================================
//  AY-3-8910 sound generator (no I/O ports)
//
//  ce : one pulse per chip clock.
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//============================================================================

module ay8910
(
	input             clk,
	input             ce,
	input             reset,
	input             wr_addr,
	input             wr_data,
	input       [7:0] din,
	output reg [15:0] snd       // sum of the three channels, 0 to 32766
);

reg [3:0] ra; reg active;
reg [7:0] r[0:13];

// everything runs from clock / 8
reg  [2:0] div;
always @(posedge clk) if (reset) div <= 0; else if (ce) div <= div + 1'd1;
wire tick = ce & (div == 7);

reg env_restart;
integer i;
always @(posedge clk) begin
	env_restart <= 0;
	if (reset) begin
		ra <= 0; active <= 0; env_restart <= 1;
		for (i=0;i<14;i=i+1) r[i] <= 0;
	end
	else begin
		if (wr_addr) begin active <= (din[7:4] == 0); if (din[7:4] == 0) ra <= din[3:0]; end
		if (wr_data && active && ra < 14) begin
			r[ra] <= din;
			if (ra == 13) env_restart <= 1;
		end
	end
end

// tones
reg [11:0] tc[0:2]; reg [2:0] tone;
wire [11:0] tp[0:2];
assign tp[0] = {r[1][3:0], r[0]};
assign tp[1] = {r[3][3:0], r[2]};
assign tp[2] = {r[5][3:0], r[4]};
always @(posedge clk)
	if (reset) begin tone <= 0; for (i=0;i<3;i=i+1) tc[i] <= 0; end
	else if (tick) for (i=0;i<3;i=i+1)
		if ({1'b0,tc[i]} + 13'd1 >= {1'b0,tp[i]}) begin tc[i] <= 0; tone[i] <= ~tone[i]; end
		else tc[i] <= tc[i] + 1'd1;

// noise
reg [4:0] nc; reg np; reg [16:0] rng;
always @(posedge clk)
	if (reset) begin nc <= 0; np <= 0; rng <= 1; end
	else if (tick) begin
		if ({1'b0,nc} + 6'd1 >= {1'b0,r[6][4:0]}) begin
			nc <= 0; np <= ~np;
			if (np) rng <= {rng[0] ^ rng[3], rng[16:1]};
		end
		else nc <= nc + 1'd1;
	end

// envelope: 16 steps, one step every 16 * period clocks
reg [16:0] ec; reg [3:0] es; reg att, hold_done;
wire       cont = r[13][3];
wire       e_hold = ~cont | r[13][0];
wire       e_alt  = cont ? r[13][1] : r[13][2];
wire [16:0] ep = {r[12], r[11], 1'b0};
always @(posedge clk)
	if (env_restart) begin es <= 15; att <= r[13][2]; hold_done <= 0; if (reset) ec <= 0; end
	else if (tick && !hold_done) begin
		if ({1'b0,ec} + 18'd1 >= {1'b0,ep}) begin
			ec <= 0;
			es <= es - 1'd1;
			if (es == 0) begin
				if (e_alt) att <= ~att;
				if (e_hold) begin hold_done <= 1; es <= 0; end
			end
		end
		else ec <= ec + 1'd1;
	end
wire [3:0] env = es ^ {4{att}};

// output levels into a 1k load
function [13:0] level(input [3:0] v);
	case (v)
		0:level=0;     1:level=148;   2:level=193;   3:level=252;
		4:level=343;   5:level=476;   6:level=639;   7:level=1040;
		8:level=1283;  9:level=2101;  10:level=2909; 11:level=3863;
		12:level=5161; 13:level=6539; 14:level=8656; 15:level=10922;
	endcase
endfunction

wire [2:0] on = (tone | r[7][2:0]) & ({3{rng[0]}} | r[7][5:3]);
reg [13:0] ca, cb, cc;
always @(posedge clk) begin
	ca  <= on[0] ? level(r[8][4]  ? env : r[8][3:0])  : 14'd0;
	cb  <= on[1] ? level(r[9][4]  ? env : r[9][3:0])  : 14'd0;
	cc  <= on[2] ? level(r[10][4] ? env : r[10][3:0]) : 14'd0;
	snd <= {2'd0,ca} + {2'd0,cb} + {2'd0,cc};
end

endmodule
