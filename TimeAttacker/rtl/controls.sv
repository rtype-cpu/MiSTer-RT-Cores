// One player's bat position from a spinner, a paddle, an analog stick or a pad.
// The device that moved last is the one that counts.
module bat_input
(
	input             clk,
	input             reset,
	input             frame,         // one clock per picture
	input       [8:0] spinner,       // bit 8 changes with every new value
	input       [7:0] paddle,        // 0..255
	input       [7:0] stick,         // -127..127
	input             left, right,
	input       [1:0] spin_speed,    // 0 normal, 1 half, 2 double, 3 quadruple
	input             spin_reverse,
	input       [1:0] pad_speed,     // 0 normal, 1 slow, 2 fast
	output      [7:0] pos            // 13..232, the range the game allows
);
localparam signed [12:0] MIN = 13'sd52, MAX = 13'sd928;

reg  signed [12:0] p;                // in quarters of a line
assign pos = p[9:2];

wire signed [12:0] sd  = {{5{spinner[7]}}, spinner[7:0]};
wire signed [12:0] sdr = spin_reverse ? -sd : sd;
reg  signed [12:0] sdelta;
always @(*) case (spin_speed)
	1:       sdelta = sdr <<< 1;
	2:       sdelta = sdr <<< 3;
	3:       sdelta = sdr <<< 4;
	default: sdelta = sdr <<< 2;
endcase

wire [15:0] pad_scaled = paddle * 8'd220;                // 0..219 after dividing by 256
wire signed [12:0] from_paddle = {3'b000, pad_scaled[15:6]};
wire signed [15:0] st_wide   = {{8{stick[7]}}, stick};
wire signed [15:0] st_scaled = st_wide * 16'sd112;       // -112..111 after dividing by 128
wire signed [12:0] from_stick = {{2{st_scaled[15]}}, st_scaled[15:5]};

wire signed [12:0] step = (pad_speed == 1) ? 13'sd8 : (pad_speed == 2) ? 13'sd24 : 13'sd14;
wire stick_on = ($signed(stick) > 8'sd12) || ($signed(stick) < -8'sd12);

reg       spin_old, stick_use;
reg [7:0] paddle_old;
reg signed [12:0] n;
always @(posedge clk) begin
	spin_old <= spinner[8];
	paddle_old <= paddle;
	n = p;
	if (spinner[8] != spin_old) begin n = p + sdelta; stick_use <= 0; end
	else if (paddle != paddle_old) begin n = MIN + from_paddle; stick_use <= 0; end
	else if (frame) begin
		if (left ^ right) begin n = right ? p + step : p - step; stick_use <= 0; end
		else if (stick_on | stick_use) begin n = 13'sd490 + from_stick; stick_use <= 1; end
	end
	p <= (n < MIN) ? MIN : (n > MAX) ? MAX : n;
	if (reset) begin p <= 13'sd490; stick_use <= 0; end
end
endmodule
