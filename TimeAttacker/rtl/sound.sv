//============================================================================
//  Sound of Time Attacker
//
//  The three effects are taps of the line counter (measured on recordings of
//  a board: 1953, 977 and 488 Hz, repeating every 256 lines), switched by a
//  latch and dying away. The victory tune is an Epson 7910CQ melody chip whose
//  contents were never dumped. It plays Camptown Races (S. Foster, 1850), here
//  as a list of notes with the pitches and lengths heard on a board.
//============================================================================
// The effects are tones of the line counter, from recordings of a real board; this differs
// from MAME, which plays a short sample.
module sound
(
	input                clk,        // 32 MHz
	input                reset,
	input                ce_pix,     // 4 MHz, for the filter
	input                line_in,    // one clock per picture line
	input          [7:0] v,          // line counter
	input          [3:0] gate,       // 0 bat, 1 wall, 2 brick, 3 victory tune
	input                halt,       // pause: silent, everything stands still
	output reg signed [15:0] audio
);
wire line = line_in & ~halt;

// envelopes, stepped once per line (15625 Hz)
reg [19:0] env[3];
always @(posedge clk) begin
	integer i;
	if (reset) for (i = 0; i < 3; i = i + 1) env[i] <= 0;
	else if (line) for (i = 0; i < 3; i = i + 1) begin
		if (gate[i])     env[i] <= env[i] + ((20'hFFFFF - env[i]) >> 8);
		else case (i)    // die away in 0.29, 0.13 and 0.40 s, as on the recordings
			0:       env[i] <= env[i] - (env[i] >> 12) + (env[i] >> 15) - |env[i];
			1:       env[i] <= env[i] - (env[i] >> 11) - |env[i];
			default: env[i] <= env[i] - (env[i] >> 13) - (env[i] >> 15) - |env[i];
		endcase
	end
end

// The recordings hold slower taps too, which make the tones rough
wire signed [7:0] w_bat   = (v[3] ? 8'sd29 : -8'sd29) + (v[5] ? 8'sd9 : -8'sd9) + (v[6] ? 8'sd8 : -8'sd8);
wire signed [7:0] w_wall  = v[5]  ? (v[2] ? 8'sd27 : -8'sd27) : (v[2] ? 8'sd83 : -8'sd83);
wire signed [7:0] w_brick = (v[4] ? 8'sd31 : -8'sd31) + (v[7] ? 8'sd5 : -8'sd5);

// ---- victory tune ----
localparam D5 = 3'd1, E5 = 3'd2, FS5 = 3'd3, A5 = 3'd4, B5 = 3'd5;
reg  [4:0] note;
reg  [5:0] cur;              // pitch, length in steps of 0.305 s
always @(*) case (note)
	0:  cur = {A5, 3'd1};  1:  cur = {A5, 3'd1};  2:  cur = {FS5,3'd1};  3:  cur = {A5, 3'd1};
	4:  cur = {B5, 3'd1};  5:  cur = {A5, 3'd1};  6:  cur = {FS5,3'd2};
	7:  cur = {FS5,3'd1};  8:  cur = {E5, 3'd3};  9:  cur = {FS5,3'd1};  10: cur = {E5, 3'd3};
	11: cur = {A5, 3'd1};  12: cur = {A5, 3'd1};  13: cur = {FS5,3'd1};  14: cur = {A5, 3'd1};
	15: cur = {B5, 3'd1};  16: cur = {A5, 3'd1};  17: cur = {FS5,3'd2};
	18: cur = {E5, 3'd2};  19: cur = {FS5,3'd1};  20: cur = {E5, 3'd1};
	default: cur = {D5, 3'd4};
endcase

reg [14:0] half;             // half a period in clocks
always @(*) case (cur[5:3])
	D5:      half = 15'd27118;
	E5:      half = 15'd24140;
	FS5:     half = 15'd21459;
	A5:      half = 15'd18180;
	default: half = 15'd16093;
endcase

localparam STEP = 13'd4766;  // lines per step
localparam STOP = 13'd4688;  // the chip stops 0.2 to 0.5 s after its input falls: 0.3 s
reg [12:0] step, stop;
reg  [2:0] len;
reg        playing, sq, start;
reg [14:0] cnt;
reg [19:0] menv;
always @(posedge clk) begin
	if (!halt) begin
		cnt <= cnt + 1'd1;
		if (cnt >= half) begin cnt <= 0; sq <= ~sq; end
	end
	if (reset) begin
		playing <= 0; note <= 0; step <= 0; len <= 0; menv <= 0; stop <= 0; start <= 0;
	end
	else if (line) begin
		menv <= menv - (menv >> 13) - (menv >> 15) - |menv;
		if (gate[3]) stop <= STOP; else if (stop != 0) stop <= stop - 1'd1;
		if (!playing) begin
			note <= 0; step <= 0; len <= 0; start <= 1;
			if (gate[3]) playing <= 1;
		end
		else if (!gate[3] && stop == 0) playing <= 0;
		else begin
			start <= 0;
			if (start) menv <= 20'hFFFFF;
			step <= step + 1'd1;
			if (step == STEP - 1'd1) begin
				step <= 0;
				len <= len + 1'd1;
				if (len + 1'd1 == cur[2:0]) begin
					len <= 0; start <= 1;
					note <= (note == 5'd21) ? 5'd0 : note + 1'd1;
				end
			end
		end
	end
end

// ---- mixer ----
reg signed [19:0] m0, m1, m2, m3;
wire signed [19:0] sum = m0 + m1 + m2 + m3;
reg  signed [27:0] f1, f2;
wire signed [27:0] sum_w = {sum[19], sum, 7'd0};
wire signed [27:0] big = f2 >>> 7;
wire signed [19:0] out = big[19:0];
always @(posedge clk) begin
	m0 <= (w_bat   * $signed({1'b0, env[0][19:12]}));
	m1 <= (w_wall  * $signed({1'b0, env[1][19:12]}));
	m2 <= (w_brick * $signed({1'b0, env[2][19:12]}));
	m3 <= (sq ? 20'sd31 : -20'sd31) * $signed({1'b0, menv[19:12]});
	// two low-pass steps of 5 kHz: the recordings hold little above that
	if (ce_pix && !halt) begin
		f1 <= f1 + ((sum_w - f1) >>> 7);
		f2 <= f2 + ((f1 - f2) >>> 7);
	end
	if (reset) begin f1 <= 0; f2 <= 0; end
	audio <= halt ? 16'sd0 : (out > 20'sd32767) ? 16'sd32767 : (out < -20'sd32768) ? 16'sh8000 : out[15:0];
end
endmodule
