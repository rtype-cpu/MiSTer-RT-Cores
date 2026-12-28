//============================================================================
//  SN76489A / SN76496 sound chip
//
//  Three square waves and one noise channel, each with 2 dB volume steps.
//  The counters step once every 16 clocks. A period of 0 counts as 1024.
//  Written from the behaviour described in MAME's sn76496.cpp.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module sn76489
(
	input             clk,
	input             ce,           // chip clock
	input             reset,

	input             we,           // one clock
	input       [7:0] din,

	output reg [14:0] dout          // unsigned sum of the four channels
);

reg  [9:0] tone[3];
reg  [3:0] vol[4];
reg  [2:0] noise;                   // [2] white, [1:0] rate
reg  [2:0] last;

reg [10:0] cnt[3];
reg  [3:0] out;
reg [16:0] lfsr;
reg  [3:0] div;

wire [2:0] r = din[7] ? din[6:4] : last;

function automatic [10:0] tone_period(input [9:0] t);
	return (t == 0) ? 11'd1024 : {1'b0, t};
endfunction

// The register pair changes in two writes, as in the chip.
wire [11:0] noise_period = (noise[1:0] == 2'd3) ? {tone_period(tone[2]), 1'b0} : 12'd32 << noise[1:0];

reg [11:0] ncnt;                    // the noise period can be twice that of a tone
integer i;
always @(posedge clk) begin
	if (ce) begin
		div <= div + 1'd1;
		if (div == 4'd15) begin
			for (i = 0; i < 3; i = i + 1) begin
				if (cnt[i] <= 11'd1) begin
					out[i] <= ~out[i];
					cnt[i] <= tone_period(tone[i]);
				end
				else cnt[i] <= cnt[i] - 1'd1;
			end
			if (ncnt <= 12'd1) begin
				lfsr <= {lfsr[2] ^ (lfsr[3] & noise[2]), lfsr[16:1]};
				ncnt <= noise_period;
			end
			else ncnt <= ncnt - 1'd1;
		end
	end

	if (we) begin
		if (din[7]) last <= din[6:4];
		case (r)
			3'd0, 3'd2, 3'd4:
				if (din[7]) tone[r[2:1]][3:0] <= din[3:0];
				else        tone[r[2:1]][9:4] <= din[5:0];
			3'd6: begin
				noise <= din[2:0];
				lfsr  <= 17'h10000;
			end
			default: vol[r[2:1]] <= din[3:0];
		endcase
	end

	if (reset) begin
		for (i = 0; i < 3; i = i + 1) begin
			tone[i] <= 0;
			cnt[i]  <= 0;
		end
		for (i = 0; i < 4; i = i + 1) vol[i] <= 4'hF;  // silent until the game sets a volume (Perfect Billiard waits 59 ms)
		noise <= 0;
		last  <= 0;
		ncnt  <= 0;
		out   <= 0;
		lfsr  <= 17'h10000;
		div   <= 0;
	end
end

function automatic [12:0] level(input [3:0] v);
	case (v)
		4'd0:  return 13'd8191;
		4'd1:  return 13'd6506;
		4'd2:  return 13'd5168;
		4'd3:  return 13'd4105;
		4'd4:  return 13'd3260;
		4'd5:  return 13'd2590;
		4'd6:  return 13'd2057;
		4'd7:  return 13'd1634;
		4'd8:  return 13'd1298;
		4'd9:  return 13'd1031;
		4'd10: return 13'd819;
		4'd11: return 13'd650;
		4'd12: return 13'd516;
		4'd13: return 13'd410;
		4'd14: return 13'd326;
		4'd15: return 13'd0;
	endcase
endfunction

reg [12:0] amp[4];
always @(posedge clk) begin
	for (i = 0; i < 3; i = i + 1) amp[i] <= out[i] ? level(vol[i]) : 13'd0;
	amp[3] <= lfsr[0] ? level(vol[3]) : 13'd0;
	dout   <= {2'b00, amp[0]} + {2'b00, amp[1]} + {2'b00, amp[2]} + {2'b00, amp[3]};
end

endmodule
