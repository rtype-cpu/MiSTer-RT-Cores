//============================================================================
//  Sound of the NB-8201 board, as far as Trivia Master uses it
//
//  A 3-0   tone: a 74163 loads this number and counts lines / 2 (7812.5 Hz) up to
//          15, then turns a flip-flop over. 15: stands still.
//  B 3-0   key of the TMS3615 organ chip, 0-12 (G to G). 13, 14 none. 15 none, and
//          all keys fade fast.
//  B 7-6   clock of the organ chip: 375 kHz, 750 kHz, 1.5 MHz, 1.5 MHz
//
//  Each of the 13 keys has a capacitor of 1 uF. The decoder charges it through
//  150 ohm, a MOS transistor in the chip empties it: at first with a constant
//  current (12 V to 3 V in 0.46 s), then slower and slower. So a key rings on
//  while the next ones are played. 8' and 16' are mixed 1:1.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module trivia_sound
(
	input             clk,
	input             cen,         // 1.5 MHz
	input             reset,
	input             tone_clk,    // 7812.5 Hz, one clk long
	input       [7:0] a, b,
	output reg signed [15:0] audio = 0
);

////////////////////   organ   ////////////////////

function [8:0] divisor(input [3:0] k);                 // data sheet, 8 foot
	case (k)
		0: divisor = 9'd478;  1: divisor = 9'd451;  2: divisor = 9'd426;  3: divisor = 9'd402;
		4: divisor = 9'd379;  5: divisor = 9'd358;  6: divisor = 9'd338;  7: divisor = 9'd319;
		8: divisor = 9'd301;  9: divisor = 9'd284; 10: divisor = 9'd268; 11: divisor = 9'd253;
		default: divisor = 9'd239;
	endcase
endfunction

reg [1:0] pre = 0;
always @(posedge clk) if (cen) pre <= pre + 1'd1;
wire cen_t = cen && (b[7] || (b[6] ? pre[0] : &pre));

// one key at a time: voltage of its capacitor, 1 V = 2^24
localparam [27:0] FULL = 28'd201326592;                // 12 V
localparam [15:0] G_SLOW = 16'd13025, G_FAST = 16'd43622;  // 3.18 V and 10.65 V, 1 V = 4096
reg  [27:0] v[0:12];
reg   [3:0] key = 0;
wire        damp = b[3:0] == 15;
reg  [27:0] vk;
reg  [15:0] m;
reg  [16:0] m2;
reg  [32:0] prod;
reg   [2:0] st = 0;
wire [15:0] g  = damp ? G_FAST : G_SLOW;
wire [27:0] up = (FULL - vk) >> 4;                     // 150 us
wire [37:0] dn = (prod * 5'd21) >> 20;                 // 1.877 uA/V2 for 10.7 us
integer n;
initial for (n = 0; n < 13; n = n + 1) v[n] = 0;
always @(posedge clk) begin
	st <= {st[1:0], cen};
	if (cen)   vk <= key < 13 ? v[key] : 28'd0;
	if (st[0]) begin m <= vk[27:12] < g ? vk[27:12] : g; m2 <= {g, 1'b0} - (vk[27:12] < g ? vk[27:12] : g); end
	if (st[1]) prod <= m * m2;
	if (st[2]) begin
		if (key < 13) v[key] <= key == b[3:0] ? vk + up : vk > dn[27:0] ? vk - dn[27:0] : 28'd0;
		key <= key + 1'd1;
	end
	if (reset) for (n = 0; n < 13; n = n + 1) v[n] <= 0;
end

wire signed [13:0] part[0:12];
genvar i;
generate for (i = 0; i < 13; i++) begin : tones
	reg [8:0] c = 0;
	reg       s16 = 0, s8 = 0;
	always @(posedge clk) if (cen_t) begin
		c  <= c == divisor(i) - 1'd1 ? 9'd0 : c + 1'd1;
		if (c == 0) s16 <= ~s16;
		s8 <= c < divisor(i) >> 1;
	end
	reg signed [13:0] p = 0;
	always @(posedge clk) p <= s8 != s16 ? 14'sd0 : s8 ? $signed({2'b00, v[i][27:16]}) : -$signed({2'b00, v[i][27:16]});
	assign part[i] = p;
end endgenerate

reg signed [15:0] s0, s1, s2, s3;
reg signed [16:0] organ = 0;                           // one key: 3072
always @(posedge clk) begin
	s0 <= part[0] + part[1] + part[2];
	s1 <= part[3] + part[4] + part[5];
	s2 <= part[6] + part[7] + part[8];
	s3 <= part[9] + part[10] + part[11] + part[12];
	organ <= s0 + s1 + s2 + s3;
end

////////////////////   tone   ////////////////////

reg [3:0] tc = 15;
reg       tone = 0;
always @(posedge clk) begin
	if (tone_clk) begin
		tc <= &tc ? a[3:0] : tc + 1'd1;
		if (tc == 14) tone <= ~tone;
	end
	if (reset) tc <= 15;
end

////////////////////   mixer   ////////////////////

// Organ: +-0.25 V for each of 8' and 16' through 20 kohm = 25 uA; tone: +-1.65 V through 47 kohm = 35 uA
reg         [4:0] nr = 0;
reg signed [22:0] sum = 0;
reg signed [17:0] mean = 0;
reg signed [31:0] dc = 0;
wire signed [17:0] in  = organ + (tone ? 18'sd4300 : -18'sd4300);
wire signed [18:0] ac  = mean - (dc >>> 14);
wire signed [28:0] big = ac * 10'sd375;
wire signed [20:0] out = big >>> 8;
always @(posedge clk) begin
	if (cen) begin
		nr <= nr + 1'd1;
		if (&nr) begin mean <= sum >>> 5; sum <= in; end
		else     sum <= sum + in;
	end
	if (st[0] && nr == 0) begin                        // coupling capacitors
		dc    <= dc + ac;
		audio <= out > 32767 ? 16'sd32767 : out < -32768 ? -16'sd32768 : out[15:0];
	end
end

endmodule
