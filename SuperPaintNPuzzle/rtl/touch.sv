//
// Touch panel with a MicroTouch controller, as the program sees it on its serial port: 9600 baud, 8N1.
// Only what is needed here: commands get an answer, and in stream mode (MS) with hexadecimal format (FH)
// a finger on the glass gives <01> XXX , YYY <0D> over and over. No program of a real controller is used.
//
module touch
(
	input            clk,
	input            ce,
	input            reset,
	input            tick,       // 1.8432 MHz
	input            rx_v,       // byte from the board
	input      [7:0] rx_d,
	output reg       tx_v,       // byte to the board, when its last bit is over
	output reg [7:0] tx_d,

	input            press,
	input      [9:0] x, y        // place in the numbers of the controller, 0 to 3FF
);
reg [7:0] cmd[0:3];
reg [3:0] n = 0;
reg       ready = 0, stream = 0, hex = 0;       // reset once; mode; format known
reg [1:0] what = 0;                             // 1 = OK, 2 = identity, 3 = status
reg       go = 0;

reg [9:0] lx, ly;                               // place that is being sent, and the last one
reg       down = 0;                             // finger was there in the last report
function [7:0] h(input [3:0] v); h = v < 10 ? 8'h30 + v : 8'h37 + v; endfunction

localparam [1:0] NONE = 0, REPLY = 1, SPOT = 2;
reg  [1:0] src = NONE;
reg  [3:0] pos = 0;
reg [11:0] slot = 0;                            // 1/835 s, when the controller looks for work
reg [10:0] bits = 0;                            // 1920 clocks for one byte
reg  [7:0] sh;
reg        busy = 0;

reg [7:0] rom;
always @* begin
	rom = 8'h0D;
	if (src == SPOT) case (pos)
		0: rom = 8'h01;
		1: rom = h({2'd0, lx[9:8]}); 2: rom = h(lx[7:4]); 3: rom = h(lx[3:0]);
		4: rom = 8'h2C;
		5: rom = h({2'd0, ly[9:8]}); 6: rom = h(ly[7:4]); 7: rom = h(ly[3:0]);
		default: rom = 8'h0D;
	endcase
	else case (what)
		2: case (pos) 0: rom = 8'h01; 1: rom = "Q"; 2: rom = "1"; 3: rom = "0"; 4: rom = "1"; 5: rom = "0"; 6: rom = "0"; default: rom = 8'h0D; endcase
		3: case (pos) 0: rom = 8'h01; 1: rom = 8'h40; 2: rom = {2'b01, ready, 5'd0}; default: rom = 8'h0D; endcase
		default: case (pos) 0: rom = 8'h01; 1: rom = 8'h30; default: rom = 8'h0D; endcase
	endcase
end

always @(posedge clk) if (ce) begin
	tx_v <= 0; go <= 0;

	// commands: <01> letters <0D>
	if (rx_v) begin
		if (n < 4) cmd[n[1:0]] <= rx_d;
		if (rx_d == 8'h0D) begin n <= 0; go <= 1; end
		else if (n != 15) n <= n + 1'd1;
		if (rx_d == 8'h0D && n == 0) go <= 0;
	end
	if (go) begin
		what <= 1;
		if (cmd[0] == 8'h01) case ({cmd[1], cmd[2]})
			"MS": stream <= 1;
			"MI", "MP": stream <= 0;
			"FH": hex <= 1;
			"FT", "FD": hex <= 0;
			"OI": what <= 2;
			"OS": what <= 3;
			default: if (cmd[1] == "R" && cmd[2] == 8'h0D) ready <= 1;
		endcase
		src <= REPLY; pos <= 0;
	end

	if (tick) begin
		slot <= slot == 12'd2206 ? 12'd0 : slot + 1'd1;
		if (busy) begin
			bits <= bits + 1'd1;
			if (bits == 11'd1919) begin busy <= 0; tx_v <= 1; tx_d <= sh; end
		end
		else if (slot == 0) begin
			if (src != NONE) begin
				sh <= rom; busy <= 1; bits <= 0; pos <= pos + 1'd1;
				if (rom == 8'h0D) src <= NONE;
			end
			else if (ready & stream & hex & (press | down)) begin
				// the last place is sent once more when the finger leaves
				if (press) begin lx <= x; ly <= y; end
				down <= press; src <= SPOT; pos <= 0;
			end
		end
	end
	if (reset) begin n <= 0; ready <= 0; stream <= 0; hex <= 0; src <= NONE; busy <= 0; down <= 0; slot <= 0; end
end
endmodule
