// The sound board of Fast Invaders, after the drawing "1186 AUDIO OUT". Five analog circuits, switched by a latch of the program:
//   0 fire        noise through a narrow filter (741)                 3 march         slow triangle, clipped (741)
//   1 explosion   noise through a CA3080 with a fading envelope       4 invader hit   oscillator with a slowly moving pitch
//   2 spaceship   oscillator with a wobbling pitch, 1 = silent
// Frequencies and fading times come from the parts on the drawing. Where a value cannot be read, and for the levels, see the README.
// Runs at 96 kHz (ce) with fixed numbers, 1.0 = 65536.
// The five sounds are built from the schematics of the sound board; MAME does not model them.
module fi_sound
(
	input  logic               clk,
	input  logic               rst,
	input  logic               ce,            // 96 kHz
	input  logic               mute,
	input  logic         [4:0] snd,
	output logic signed [15:0] out
);

function automatic logic signed [31:0] mul(input logic signed [23:0] a, input logic signed [17:0] k);   // k: 1.0 = 65536
	logic signed [41:0] p; p = a * k; return 32'(p >>> 16);
endfunction
function automatic logic signed [23:0] clip(input logic signed [31:0] a, input logic signed [23:0] m);
	logic signed [31:0] lim; lim = m;
	return a > lim ? m : a < -lim ? -m : a[23:0];
endfunction

// the values between two samples are worked out in the four clocks after ce
logic [3:0] ces;
wire        en = |ces;
always_ff @(posedge clk) ces <= rst ? 4'd15 : {ces[2:0], ce};

// ---- envelope "B": a transistor fills 4.7 uF in about 1 ms, 4.7K empties it in 22 ms. The next transistor opens above 0.6 V.
logic [17:0] env[5], gain[5];
always_ff @(posedge clk) begin
	for (int i = 0; i < 5; i++) begin
		if (ce) env[i] <= snd[i] && !mute ? (env[i] >= 18'd64900 ? 18'd65535 : env[i] + 18'd630) : env[i] - (env[i] >> 11) - 18'(env[i] != 0);
		if (en) gain[i] <= env[i] > 18'd10500 ? env[i] - 18'd10500 : 18'd0;        // up to 55035
		if (rst) begin env[i] <= 0; gain[i] <= 0; end
	end
end

// ---- noise of a transistor junction
logic [22:0] lfsr;
logic signed [23:0] noise;
always_ff @(posedge clk) begin
	if (ce) begin lfsr <= {lfsr[21:0], ~(lfsr[22] ^ lfsr[17])}; noise <= lfsr[0] ? 24'sd32767 : -24'sd32767; end
	if (rst) begin lfsr <= 0; noise <= 0; end
end

// ---- fire: 741 band filter, 12K / 6.8K / 1M / 470 pF / 2.2 nF = 2.37 kHz, Q 5.8
logic signed [23:0] f_in, f_low, f_band, f_high;
always_ff @(posedge clk) begin
	if (en) begin
		f_in <= 24'(mul(noise, gain[0]) <<< 4);                   // four more bits, so that the filter rings out to nothing
		f_high <= 24'(32'(f_in) - 32'(f_low) - mul(f_band, 18'sd11272));
	end
	if (ce) begin
		f_low  <= 24'(32'(f_low)  + mul(f_band, 18'sd10170));
		f_band <= 24'(32'(f_band) + mul(f_high, 18'sd10170));
	end
	if (rst) begin f_in <= 0; f_low <= 0; f_band <= 0; f_high <= 0; end
end

// ---- explosion: 22K / 4.7 nF takes the highs off (1.5 kHz), 50 nF / 10K the lows (318 Hz)
logic signed [23:0] e_in, e_l1, e_l2;
always_ff @(posedge clk) begin
	if (en) e_in <= 24'(mul(noise, gain[1]));
	if (ce) begin
		e_l1 <= 24'(32'(e_l1) + mul(e_in - e_l1, 18'sd6278));
		e_l2 <= 24'(32'(e_l2) + mul(e_l1 - e_l2, 18'sd1350));
	end
	if (rst) begin e_in <= 0; e_l1 <= 0; e_l2 <= 0; end
end

// ---- spaceship: 12K / 220 nF = 172 Hz, up to about 300 Hz while the slow oscillator (6.8K / 10 uF, 6.7 Hz) opens a transistor
logic [31:0] s_slow, s_ph;
logic signed [23:0] s_ctl, s_out;
always_ff @(posedge clk) begin
	if (ce) begin
		s_slow <= s_slow + 32'd299751;
		s_ctl  <= 24'(32'(s_ctl) + mul((s_slow[31] ? 24'sd65535 : 24'sd0) - s_ctl, 18'sd14));         // 48 ms
		s_ph   <= snd[2] || mute ? 32'd0 : s_ph + 32'd7695226 + 32'(24'(s_ctl) * 7'd87);
		s_out  <= 24'(32'(s_out) + mul((snd[2] || mute ? 24'sd0 : s_ph[31] ? 24'sd32767 : -24'sd32767) - s_out, 18'sd542));   // 12.5K / 0.1 uF
	end
	if (rst) begin s_slow <= 0; s_ph <= 0; s_ctl <= 0; s_out <= 0; end
end

// ---- march: triangle 330K / 56 nF, 68K / 220K = 44 Hz, switched, clipped by the 741, then 47K / 0.33 uF
logic [31:0] m_ph;
logic signed [23:0] m_tri, m_sw, m_out;
always_ff @(posedge clk) begin
	if (en) m_tri <= m_ph[31] ? 24'sd49151 - 24'(m_ph[30:15]) : 24'(m_ph[30:15]) - 24'sd16384;                // about -16384 to 49151
	if (en) m_sw <= clip(32'(mul(m_tri, gain[3])) <<< 2, 24'sd32767);
	if (ce) begin
		m_ph  <= m_ph + 32'd1957842;
		m_out <= 24'(32'(m_out) + mul(m_sw - m_out, 18'sd67));
	end
	if (rst) begin m_ph <= 0; m_tri <= 0; m_sw <= 0; m_out <= 0; end
end

// ---- invader hit: 68K / 33 nF = 200 Hz, up to about 350 Hz, moved by 1M / 0.18 uF (2.5 Hz)
logic [31:0] h_slow, h_ph;
logic signed [23:0] h_in, h_l1, h_l2;
wire  [15:0] h_tri = h_slow[31] ? ~h_slow[30:15] : h_slow[30:15];
always_ff @(posedge clk) begin
	if (en) h_in <= 24'(mul(h_ph[31] ? 24'sd32767 : -24'sd32767, gain[4]));
	if (ce) begin
		h_slow <= h_slow + 32'd111848;
		h_ph   <= h_ph + 32'd8947849 + 32'(h_tri * 7'd102);
		h_l1   <= 24'(32'(h_l1) + mul(h_in - h_l1, 18'sd1442));     // 1K and the transistor / 0.47 uF
		h_l2   <= 24'(32'(h_l2) + mul(h_l1 - h_l2, 18'sd680));      // 0.1 uF / 10K
	end
	if (rst) begin h_slow <= 0; h_ph <= 0; h_in <= 0; h_l1 <= 0; h_l2 <= 0; end
end

// ---- mixer. The levels are set by ear and by the trimmers' purpose, not measured.
logic signed [31:0] sum;
logic signed [23:0] dc, mixed;
always_ff @(posedge clk) begin
	if (en) sum <= (32'(f_band) >>> 8) + (32'(f_band) >>> 9) + (32'(e_l1) - 32'(e_l2)) + (32'(s_out) >>> 1) + (32'(m_out) <<< 1) + ((32'(h_l1) - 32'(h_l2)) >>> 1);
	if (en) mixed <= clip(sum - 32'(dc), 24'sd32000);
	if (ce) dc <= 24'(32'(dc) + mul(clip(sum - 32'(dc), 24'sd260000), 18'sd128));    // 30 Hz: the 4.7 uF at the output
	if (en) out <= 16'(mixed);
	if (rst) begin sum <= 0; dc <= 0; mixed <= 0; out <= 0; end
end
endmodule
