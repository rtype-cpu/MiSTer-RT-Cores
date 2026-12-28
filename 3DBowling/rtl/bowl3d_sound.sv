//============================================================================
//  3-D Bowling: INVENTED sounds
//
//  Nothing here comes from the machine. The sound board (024-0064) is on no
//  drawing that was found and no recording of it is known. Only the moments are
//  real: the program sets one bit of 0C00 for each sound.
//
//    0  ball comes back (a short pulse)     4  applause (three times)
//    1  ball rolls, fast                    5  a step of the bowler (a short pulse)
//    2  ball hits the pins                  6  ball falls into the gutter
//    3  sweeper takes the pins away         7  ball rolls, slow
//
//  For the gutter the program means to set bit 6, but a wrong register at 0A7A sets nearly
//  all of them (FC or FD). Here bit 6 counts alone.
//
//  A noise shift register, filters of one pole and falling envelopes.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module bowl3d_sound
(
	input             clk,           // 40 MHz
	input             ce,            // 5 MHz
	input             reset,
	input             pause,
	input             on,
	input       [7:0] bits_in,
	output reg signed [15:0] audio
);

wire [7:0] bits = bits_in[6] ? 8'h40 : bits_in;

// 5 MHz / 128 = 39 kHz for all of it
reg [6:0] pre = 0;
always @(posedge clk) if (ce && !pause) pre <= pre + 1'd1;
wire tick = ce && !pause && pre == 0;

reg [16:0] lfsr = 17'h1ACE5;
always @(posedge clk) if (tick) lfsr <= {lfsr[15:0], lfsr[16] ^ lfsr[13]};
wire signed [15:0] noise = lfsr[0] ? 16'sd16000 : -16'sd16000;

// Pulses can be as short as 100 microseconds: remember them until the next tick
reg [7:0] old = 0, go = 0;
always @(posedge clk) begin
	old <= bits;
	go  <= (go & {8{~tick}}) | (bits & ~old);
	if (reset) begin old <= 0; go <= 0; end
end

// Filters: low rumble, middle, bright
reg signed [23:0] lp1 = 0, lp2 = 0, lp3 = 0;
wire signed [23:0] n24 = {noise, 8'd0};
always @(posedge clk) if (tick) begin
	lp1 <= lp1 + ((n24 - lp1) >>> 7);             // about 50 Hz
	lp2 <= lp2 + ((n24 - lp2) >>> 4);             // about 400 Hz
	lp3 <= lp3 + ((n24 - lp3) >>> 2);             // about 1800 Hz
end

// Envelopes, 0 to 255 in the upper byte
reg [15:0] e_roll = 0, e_pins = 0, e_step = 0, e_gut = 0, e_clap = 0, e_sweep = 0, e_back = 0;
reg [19:0] wave = 0;
function [15:0] fall(input [15:0] e, input [3:0] s); fall = e - ((e >> s) + 16'(|e)); endfunction
always @(posedge clk) begin
	if (tick) begin
		wave    <= wave + 1'd1;
		e_roll  <= (bits[1] | bits[7]) ? ((e_roll < 16'hB000) ? e_roll + 16'd16 : e_roll) : fall(e_roll, 4'd10);
		e_sweep <= bits[3] ? ((e_sweep < 16'h9000) ? e_sweep + 16'd16 : e_sweep) : fall(e_sweep, 4'd10);
		e_pins  <= go[2] ? 16'hFFFF : fall(e_pins, 4'd13);
		e_gut   <= go[6] ? 16'hFFFF : fall(e_gut, 4'd12);
		e_step  <= go[5] ? 16'hFFFF : fall(e_step, 4'd9);
		e_back  <= go[0] ? 16'hFFFF : fall(e_back, 4'd14);
		e_clap  <= go[4] ? 16'hFFFF : fall(e_clap, 4'd14);
	end
	if (reset) begin e_roll <= 0; e_sweep <= 0; e_pins <= 0; e_gut <= 0; e_step <= 0; e_back <= 0; e_clap <= 0; end
end

function signed [15:0] by(input signed [15:0] x, input [15:0] e);
	reg signed [24:0] m;
	begin m = x * $signed({1'b0, e[15:8]}); by = m[23:8]; end
endfunction

wire signed [15:0] low  = lp1[23:8] <<< 2, mid = lp2[23:8], high = noise - lp3[23:8];
wire signed [15:0] wob  = (bits[1] ? wave[11] : wave[12]) ? low : (low >>> 1);    // the ball turns
wire signed [15:0] clap = (lfsr[6:3] == 0) ? high : 16'sd0;                       // single claps
wire signed [15:0] ring = wave[4] ? 16'sd5000 : -16'sd5000;                       // wood of the pins, about 1200 Hz

reg signed [15:0] s0, s1, s2, s3, s4, s5, s6, s7;
reg signed [18:0] sum;
always @(posedge clk) begin
	s0 <= by(wob, e_roll);
	s1 <= by(mid, e_pins);
	s2 <= by(ring, {e_pins[15:8] & {8{lfsr[5]}}, 8'd0});
	s3 <= by(mid, e_gut);
	s4 <= by(low, e_step);
	s5 <= by(clap, e_clap);
	s6 <= by(high >>> 2, e_sweep);
	s7 <= by(low >>> 1, e_back);
	sum <= s0 + s1 + s2 + s3 + s4 + s5 + s6 + s7;
	audio <= (!on || pause || reset) ? 16'sd0 : (sum > 19'sd32767) ? 16'sd32767 : (sum < -19'sd32768) ? -16'sd32768 : sum[15:0];
end

endmodule
