//============================================================================
//  Texas Instruments SN76496: three tones, noise, 2 dB volume steps
//
//  A byte is taken when ce_n falls (WE is tied to it on this board). READY then
//  goes low for 32 clocks of the chip. The sound program waits for that.
//
//  The noise register (17 bits, taps 2 and 3) and the volume steps are those
//  found on real chips by the MAME team (sn76496.cpp).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sn76496
(
	input             clk,
	input             cen,          // clock of the chip
	input             hold,         // stand still
	input             reset_n,
	input             ce_n,
	input       [7:0] din,
	output            ready,
	output     [14:0] sound         // unsigned
);

reg  [9:0] period[0:2];
reg  [3:0] vol[0:3];
reg  [2:0] noise;                   // white, rate
reg  [2:0] sel;                     // register of the last byte with bit 7 set
reg        ce_old;
reg  [5:0] busy;
assign ready = (busy == 0);

wire       write = ce_old & ~ce_n;
wire [2:0] r     = din[7] ? din[6:4] : sel;
reg        noise_reset;

always @(posedge clk) if (~hold) begin
	ce_old      <= ce_n;
	noise_reset <= 0;
	if (cen && busy != 0) busy <= busy - 1'd1;
	if (write) begin
		busy <= 6'd32;
		if (din[7]) sel <= din[6:4];
		if (r[0])           vol[r[2:1]] <= din[3:0];
		else if (r == 3'd6) begin noise <= din[2:0]; noise_reset <= 1; end
		else if (din[7])    period[r[2:1]][3:0] <= din[3:0];
		else                period[r[2:1]][9:4] <= din[5:0];
	end
	if (!reset_n) begin
		ce_old <= 1; busy <= 0; sel <= 3'd3; noise <= 0; noise_reset <= 1;
		period[0] <= 0; period[1] <= 0; period[2] <= 0;
		vol[0] <= 4'hF; vol[1] <= 4'hF; vol[2] <= 4'hF; vol[3] <= 4'hF;   // silent, real chips start at random
	end
end

reg  [3:0] pre = 0;
wire       tick = cen & (&pre);     // 1/16
reg [10:0] cnt[0:2];
reg [11:0] ncnt;
reg  [2:0] tone;
reg [16:0] lfsr;
// a period of 0 counts as 1024
function [10:0] len(input [9:0] p);
	len = {p == 0, p};
endfunction

integer i;
always @(posedge clk) begin
	if (cen) pre <= pre + 1'd1;
	if (tick) begin
		for (i = 0; i < 3; i = i + 1) begin
			if (cnt[i] <= 11'd1) begin cnt[i] <= len(period[i]); tone[i] <= ~tone[i]; end
			else cnt[i] <= cnt[i] - 1'd1;
		end
		if (ncnt <= 12'd1) begin
			case (noise[1:0])
				2'd0: ncnt <= 12'd32;
				2'd1: ncnt <= 12'd64;
				2'd2: ncnt <= 12'd128;
				2'd3: ncnt <= {len(period[2]), 1'b0};
			endcase
			lfsr <= {lfsr[2] ^ (lfsr[3] & noise[2]), lfsr[16:1]};
		end
		else ncnt <= ncnt - 1'd1;
	end
	if (noise_reset) lfsr <= 17'h10000;
	if (!reset_n) begin
		cnt[0] <= 0; cnt[1] <= 0; cnt[2] <= 0; ncnt <= 0; tone <= 0; lfsr <= 17'h10000;
	end
end

function [12:0] level(input on, input [3:0] v);
	case ({on, v})
		5'h10: level = 13'd8191; 5'h11: level = 13'd6506; 5'h12: level = 13'd5168; 5'h13: level = 13'd4105;
		5'h14: level = 13'd3261; 5'h15: level = 13'd2590; 5'h16: level = 13'd2058; 5'h17: level = 13'd1634;
		5'h18: level = 13'd1298; 5'h19: level = 13'd1031; 5'h1A: level = 13'd819;  5'h1B: level = 13'd651;
		5'h1C: level = 13'd517;  5'h1D: level = 13'd410;  5'h1E: level = 13'd326;
		default: level = 13'd0;
	endcase
endfunction
reg [14:0] mix;
always @(posedge clk) mix <= {2'd0, level(tone[0], vol[0])} + {2'd0, level(tone[1], vol[1])} +
                             {2'd0, level(tone[2], vol[2])} + {2'd0, level(lfsr[0], vol[3])};
assign sound = mix;

endmodule
