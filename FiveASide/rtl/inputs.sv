// Players: ball counters from mouse or trackball, analog stick and pad; switches of the board
module inputs(
	input             clk,            // 48 MHz
	input             reset,
	input      [31:0] joy1, joy2,     // 0 right 1 left 2 down 3 up 4 kick 5 fast roll 6 start 1P 7 start VS 8 coin 9 service 10 test 11 pause
	input      [15:0] ana1, ana2,     // y, x signed
	input      [24:0] mouse,
	input             mouse_p2,       // the mouse belongs to player 2
	input       [1:0] mouse_speed,    // MAME's, half, double
	input       [1:0] stick_speed,
	input             turn2,          // player 2 stands on the other side of the table
	output reg [11:0] tb1x, tb1y, tb2x, tb2y,
	output reg  [2:0] sw1, sw2,
	output reg        test, pause
);
// 937.5 steps a second, about 16 in a picture
reg [15:0] dv = 0; reg [2:0] st = 0; reg mt = 0;
wire step = dv == 16'd51199;
always @(posedge clk) dv <= step ? 16'd0 : dv + 1'd1;

function automatic signed [7:0] speed(input neg, pos, input signed [7:0] an, input [1:0] sp, input fast);
	reg signed [7:0] full, a;
	begin
		full = sp == 2'd1 ? 8'sd24 : sp == 2'd2 ? 8'sd80 : 8'sd48;
		if(fast) full = 8'sd100;
		a = an > 8'sd16 ? an - 8'sd16 : an < -8'sd16 ? an + 8'sd16 : 8'sd0;  // rest position
		a = fast ? a : sp == 2'd1 ? a >>> 2 : sp == 2'd2 ? a - (a >>> 2) : a >>> 1;
		speed = neg & ~pos ? -full : pos & ~neg ? full : a;
	end
endfunction
// counts with six more bits
reg signed [17:0] p[4];
reg signed [7:0] v[4];
always @(posedge clk) begin
	v[0] <= speed(joy1[1], joy1[0], ana1[7:0],  stick_speed, joy1[5]);
	v[1] <= speed(joy1[3], joy1[2], ana1[15:8], stick_speed, joy1[5]);
	v[2] <= speed(joy2[1], joy2[0], ana2[7:0],  stick_speed, joy2[5]);
	v[3] <= speed(joy2[3], joy2[2], ana2[15:8], stick_speed, joy2[5]);
end
wire signed [15:0] mx = {{7{mouse[4]}},mouse[4],mouse[15:8]}, my = -{{7{mouse[5]}},mouse[5],mouse[23:16]};
function automatic signed [17:0] ms(input signed [15:0] m, input [1:0] sp);
	ms = sp == 2'd1 ? (m <<< 4) + (m <<< 2) + (m <<< 1) : sp == 2'd2 ? (m <<< 6) + (m <<< 4) + (m <<< 3) + (m <<< 1) : (m <<< 5) + (m <<< 3) + (m <<< 2) + m; // 0.35 1.4 0.7
endfunction
always @(posedge clk) begin
	for(int i=0;i<4;i++) if(step) p[i] <= p[i] + (18'(v[i]) <<< 2);
	if(!step) begin
		mt <= mouse[24];
		if(mt != mouse[24]) begin p[{mouse_p2,1'b0}] <= p[{mouse_p2,1'b0}] + ms(mx,mouse_speed); p[{mouse_p2,1'b1}] <= p[{mouse_p2,1'b1}] + ms(my,mouse_speed); end
	end
	if(reset) begin for(int i=0;i<4;i++) p[i] <= 0; mt <= mouse[24]; end
	// left and right run the other way round on the board
	tb1x <= -p[0][17:6]; tb1y <= p[1][17:6];
	tb2x <= turn2 ? p[2][17:6] : -p[2][17:6]; tb2y <= turn2 ? -p[3][17:6] : p[3][17:6];
	sw1 <= {joy1[8] | joy2[8], joy1[4] | (|mouse[1:0] & ~mouse_p2), joy1[6]};
	sw2 <= {joy1[9] | joy2[9], joy2[4] | (|mouse[1:0] & mouse_p2),  joy1[7] | joy2[6] | joy2[7]};
	test <= joy1[10] | joy2[10]; pause <= joy1[11] | joy2[11];
end
endmodule
