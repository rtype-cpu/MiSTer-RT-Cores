// Epson 7910 melody chip: two square voices with a plucked envelope.
//
// The tune sits in a mask ROM that nobody has read. Notes, pitch, tempo and
// envelope here are measured from a recording of the board, and the length of
// the loop (96 steps of 0.2907 s) is a guess.
module melody
(
	input                    clk,      // 48 MHz
	input                    reset,
	input                    pause,
	input                    start,    // no effect while the tune plays
	input                    stop,
	output reg signed [15:0] out
);

localparam STEP = 24'd13_953_600;       // 0.2907 s

reg        play = 0;
reg [23:0] t;
reg  [6:0] step;
reg  [5:0] pre;
reg [18:0] slow;

reg  [5:0] notes;                       // {voice B, voice A}, 0 = no new note
always @(posedge clk) if (t == 0) case (step)
	1: notes <= {3'd0, 3'd3};
	3: notes <= {3'd0, 3'd3};
	4: notes <= {3'd0, 3'd2};
	5: notes <= {3'd0, 3'd1};
	7: notes <= {3'd0, 3'd1};
	9: notes <= {3'd0, 3'd2};
	11: notes <= {3'd0, 3'd2};
	13: notes <= {3'd0, 3'd3};
	14: notes <= {3'd0, 3'd2};
	15: notes <= {3'd0, 3'd1};
	17: notes <= {3'd0, 3'd5};
	19: notes <= {3'd0, 3'd5};
	20: notes <= {3'd0, 3'd4};
	21: notes <= {3'd0, 3'd3};
	23: notes <= {3'd0, 3'd3};
	25: notes <= {3'd0, 3'd2};
	26: notes <= {3'd0, 3'd1};
	27: notes <= {3'd1, 3'd2};
	28: notes <= {3'd0, 3'd3};
	29: notes <= {3'd1, 3'd3};
	33: notes <= {3'd1, 3'd3};
	35: notes <= {3'd1, 3'd3};
	36: notes <= {3'd2, 3'd4};
	37: notes <= {3'd3, 3'd5};
	39: notes <= {3'd3, 3'd5};
	41: notes <= {3'd4, 3'd6};
	43: notes <= {3'd4, 3'd6};
	45: notes <= {3'd3, 3'd5};
	46: notes <= {3'd2, 3'd4};
	47: notes <= {3'd1, 3'd3};
	49: notes <= {3'd1, 3'd3};
	51: notes <= {3'd1, 3'd3};
	52: notes <= {3'd2, 3'd4};
	53: notes <= {3'd3, 3'd5};
	55: notes <= {3'd3, 3'd5};
	57: notes <= {3'd4, 3'd6};
	59: notes <= {3'd4, 3'd6};
	61: notes <= {3'd3, 3'd5};
	65: notes <= {3'd0, 3'd3};
	67: notes <= {3'd0, 3'd3};
	68: notes <= {3'd0, 3'd2};
	69: notes <= {3'd0, 3'd1};
	71: notes <= {3'd0, 3'd1};
	73: notes <= {3'd0, 3'd2};
	75: notes <= {3'd0, 3'd2};
	77: notes <= {3'd0, 3'd3};
	78: notes <= {3'd0, 3'd2};
	79: notes <= {3'd0, 3'd1};
	81: notes <= {3'd3, 3'd5};
	83: notes <= {3'd3, 3'd5};
	84: notes <= {3'd2, 3'd4};
	85: notes <= {3'd1, 3'd3};
	87: notes <= {3'd1, 3'd3};
	89: notes <= {3'd0, 3'd2};
	90: notes <= {3'd0, 3'd1};
	91: notes <= {3'd0, 3'd2};
	92: notes <= {3'd1, 3'd3};
	93: notes <= {3'd0, 3'd1};
	default: notes <= 6'd0;
endcase

function [9:0] half(input [2:0] n);     // half a wave, in 1/750 ms
	case (n)
		1:       half = 922;                // G#4
		2:       half = 823;                // A#4
		3:       half = 731;                // C5
		4:       half = 693;                // C#5
		5:       half = 617;                // D#5
		default: half = 548;                // F5
	endcase
endfunction

// envelope: a fast and a slow part, 60 ms and 0.7 s
reg  [2:0] note[2];
reg  [9:0] cnt[2];
reg  [1:0] sq;
reg [15:0] fast_e[2], slow_e[2];
wire       decay = (slow == 0);
wire [16:0] env0 = fast_e[0] + slow_e[0];
wire [16:0] env1 = fast_e[1] + slow_e[1];
wire [11:0] vol0 = env0[16:6] + env0[16:8];
wire [11:0] vol1 = env1[16:6] + env1[16:8];

integer i;
always @(posedge clk) begin
	if (!pause) begin
		pre  <= pre + 1'd1;
		slow <= (slow == 131_249) ? 19'd0 : slow + 1'd1;          // 2.73 ms
		for (i = 0; i < 2; i = i + 1) begin
			if (&pre) begin
				cnt[i] <= cnt[i] + 1'd1;
				if (cnt[i] >= half(note[i]) - 1'd1) begin
					cnt[i] <= 0;
					sq[i]  <= ~sq[i];
				end
			end
			if (decay) begin
				fast_e[i] <= fast_e[i] - (fast_e[i] >> 5) - (fast_e[i] >> 6);
				slow_e[i] <= slow_e[i] - (slow_e[i] >> 8);
			end
		end
		if (play) begin
			t <= t + 1'd1;
			if (t == 1) for (i = 0; i < 2; i = i + 1) if (notes[3*i +: 3] != 0) begin
				note[i]   <= notes[3*i +: 3];
				fast_e[i] <= 16'h7000;
				slow_e[i] <= 16'h7000;
			end
			if (t == STEP - 1) begin
				t    <= 0;
				step <= (step == 95) ? 7'd0 : step + 1'd1;
			end
		end
		out <= (sq[0] ? $signed({4'd0, vol0}) : -$signed({4'd0, vol0}))
		     + (sq[1] ? $signed({4'd0, vol1}) : -$signed({4'd0, vol1}));
	end
	if (start & ~play) begin
		play <= 1;
		t    <= 0;
		step <= 0;
	end
	if (stop | reset) begin
		play <= 0;
		for (i = 0; i < 2; i = i + 1) begin
			fast_e[i] <= 0;
			slow_e[i] <= 0;
		end
	end
end

endmodule
