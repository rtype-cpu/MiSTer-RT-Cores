//============================================================================
//  Music, an ADDED OPTION that is off by default
//
//  The analogue sound board of Marine Date is not known. The tunes are: the
//  program writes notes to port 5. Bit 7 is the key, bits 4 to 0 count half
//  tones, bits 6 and 5 choose the octave, and port 6 bit 0 is on while music
//  plays. So the melody is the one of the game. Its pitch (here code 80 is the
//  C of 523 Hz), its sound and its loudness are invented, and there are no effects.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module music
(
	input                    clk,
	input                    reset,
	input                    ce_pix,    // 4.9935 MHz
	input                    on,
	input              [7:0] note,
	input                    enable,    // port 6 bit 0
	output reg signed [15:0] audio
);

reg [6:0] div = 0;
wire      tick = ce_pix && div == 0;     // 48.01 kHz
always @(posedge clk) if (ce_pix) div <= (div == 0) ? 7'd103 : div - 1'd1;

// half tone 0 to 31 into tone and octave
wire [1:0] oct = (note[4:0] >= 24) ? 2'd2 : (note[4:0] >= 12) ? 2'd1 : 2'd0;
wire [4:0] sub = (oct == 2) ? 5'd24 : (oct == 1) ? 5'd12 : 5'd0;
wire [4:0] st5 = note[4:0] - sub;
reg [19:0] step;
always @* case (st5[3:0])
	4'd0 : step = 20'd182835;
	4'd1 : step = 20'd193706;
	4'd2 : step = 20'd205225;
	4'd3 : step = 20'd217428;
	4'd4 : step = 20'd230357;
	4'd5 : step = 20'd244055;
	4'd6 : step = 20'd258567;
	4'd7 : step = 20'd273942;
	4'd8 : step = 20'd290232;
	4'd9 : step = 20'd307490;
	4'd10: step = 20'd325774;
	4'd11: step = 20'd345146;
	default: step = 0;
endcase

reg  [23:0] inc, phase = 0;
reg  [15:0] env = 0;
reg         key_old = 0, att = 0;
wire        key = note[7] & enable & on;
wire  [9:0] saw = phase[23] ? ~phase[22:13] : phase[22:13];
wire signed [10:0] wave = $signed({1'b0, saw}) - 11'sd512;
wire signed [20:0] prod = wave * $signed({1'b0, env[15:7]});

always @(posedge clk) begin
	if (tick) begin
		if (key) inc <= note[5] ? ({4'd0, step} << oct) >> 1 : ({4'd0, step} << oct) << note[6];
		phase <= phase + inc;
		// up in 1 ms, slowly down while the key is held, fast when it is let go
		if (key & (att | ~key_old)) begin att <= (env < 16'd64000); if (env < 16'd64000) env <= env + 16'd1400; end
		else begin att <= 0; env <= env - (env >> (key ? 13 : 10)) - (env != 0 && !key); end
		key_old <= key;
		audio <= prod[20:5];
	end
	if (reset) begin env <= 0; att <= 0; key_old <= 0; audio <= 0; end
end
endmodule
