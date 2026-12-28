//============================================================================
//  Sound output of the two POKEYs, sheet 1
//
//  Each volume bit of a voice is a transistor that pulls the output pin to
//  ground through its own resistance (about 90K, 26.5K, 8.05K and 3.4K). The
//  pin has 1K to 5 V and 0.047 uF to ground. Both pins then meet through
//  0.1 uF at two 47K resistors, which cuts below 34 Hz. The board has one
//  loudspeaker signal.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input                    clk,        // 48.384 MHz
	input                    reset,
	input                    pause,
	input             [15:0] vol0, vol1, // four voices each
	output reg signed [15:0] audio
);

// 1K divided by the resistance of all transistors that are on, 16384 = 1
function [14:0] voice(input [3:0] v);
	voice = (v[0] ? 15'd182 : 15'd0) + (v[1] ? 15'd618 : 15'd0) + (v[2] ? 15'd2035 : 15'd0) + (v[3] ? 15'd4819 : 15'd0);
endfunction
function [15:0] load(input [15:0] v);
	load = voice(v[3:0]) + voice(v[7:4]) + voice(v[11:8]) + voice(v[15:12]);
endfunction

// One step is 32 clocks, 0.661 us. Voltages: 2^24 = 5 V.
localparam [9:0] K    = 10'd922;           // 0.661 us / 47 us, 65536 = 1
localparam [9:0] K_HP = 10'd148;           // 0.661 us / 4.7 ms, 2^20 = 1

reg  [4:0] st = 0;
reg        ch = 0;
reg [24:0] v[0:1];
initial begin v[0] = 25'h1000000; v[1] = 25'h1000000; end
wire [15:0] g      = load(ch ? vol1 : vol0);
wire [24:0] v_ch   = v[ch];
reg  [32:0] drain  = 0;                    // V * R * G
reg signed [26:0] diff = 0;                // 1 - V - V R G
reg signed [37:0] dv   = 0;

wire signed [26:0] mean = 27'(v[0]) + 27'(v[1]);                          // 2^25 = 5 V
reg  signed [37:0] dc   = 38'sh0200000000;  // charge of the 0.1 uF, 8 more bits (2^33 = 5 V)
wire signed [26:0] node = 27'(mean) - 27'(dc >>> 8);
reg  signed [36:0] dn   = 0;
wire signed [26:0] loud = (node >>> 9) + (node >>> 11) + (node >>> 12);

always @(posedge clk) begin
	st <= st + 1'd1;
	case (st)
		0, 8: begin ch <= st[3]; end
		2, 10: drain <= v_ch[24:8] * g;                      // 2^16 * 2^14
		3, 11: diff  <= 27'sh1000000 - $signed({2'b0, v_ch}) - $signed({2'b0, drain[30:6]});
		4, 12: dv    <= diff * $signed({1'b0, K});
		5, 13: if (!pause) v[ch] <= 25'($signed({1'b0, v_ch}) + (dv >>> 16));
		20: dn <= node * $signed({1'b0, K_HP});
		21: dc <= dc + 38'(dn >>> 12);
		22: audio <= (loud > 27'sd32767) ? 16'sd32767 : (loud < -27'sd32768) ? 16'sh8000 : loud[15:0];
		default: ;
	endcase
	if (reset) begin v[0] <= 25'h1000000; v[1] <= 25'h1000000; dc <= 38'sh0200000000; audio <= 0; end
end

endmodule
