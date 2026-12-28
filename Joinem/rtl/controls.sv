//============================================================================
//  Joinem, Uncle Poo, Lover Boy, Super Triv: pads to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             hold,           // game stands still
	input       [1:0] game,
	input             upright,        // Cabinet switch: both players use the same controls

	// right, left, down, up, buttons 1-4, start 1, start 2, coin 1, coin 2, pause
	input      [12:0] joy1, joy2,

	output reg  [7:0] in0, in1, in2, in3,   // active high
	output reg        pause
);

wire [12:0] any = joy1 | joy2;
wire [12:0] p1  = upright ? any : joy1;
wire [12:0] p2  = joy2;

wire [1:0] coin;
coin_slot slot1(.clk(clk), .reset(reset), .hold(hold), .press(any[10]), .coin(coin[0]));
coin_slot slot2(.clk(clk), .reset(reset), .hold(hold), .press(any[11]), .coin(coin[1]));

always @(posedge clk) begin
	pause <= any[12];
	in3   <= 8'h00;
	if (game == 2'd3) begin
		// "press one player button" is the first answer button of player 1, "two player" that of player 2
		in0 <= {3'b000, joy1[7:5], joy1[4] | any[8], 1'b0};
		in1 <= {3'b000, joy2[7:5], joy2[4] | any[9], 1'b0};
		in2 <= {6'd0, |coin, 1'b0};
	end
	else begin
		in0 <= {2'b00, p1[5:4], p1[1], p1[0], p1[2], p1[3]};
		in1 <= {2'b00, p2[5:4], p2[1], p2[0], p2[2], p2[3]};
		in2 <= {1'b0, 1'b1, 2'b00, any[9], any[8], coin[1], coin[0]};
	end
end

endmodule

// One coin for each press, however long: 0.1 s closed, then at least 0.05 s open
module coin_slot
(
	input      clk, reset, hold,
	input      press,
	output reg coin = 0
);

`ifdef VERILATOR
localparam [22:0] CLOSED = 23'd1800000, ALL = 23'd2700000;   // 18 MHz
`else
localparam [22:0] CLOSED = 23'd4800000, ALL = 23'd7200000;
`endif

reg [22:0] t = 0;
reg        old = 0, next = 0;
always @(posedge clk) begin
	old <= press;
	if (press & ~old) next <= 1;
	if (!hold) begin
		if (t != 0) t <= (t == ALL) ? 23'd0 : t + 1'd1;
		else if (next) begin t <= 1; next <= 0; end
		coin <= t != 0 && t <= CLOSED;
	end
	if (reset) begin t <= 0; next <= 0; coin <= 0; old <= 1; end
end

endmodule
