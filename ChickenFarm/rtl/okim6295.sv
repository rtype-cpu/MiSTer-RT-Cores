//============================================================================
//  OKI M6295, four ADPCM voices, pin 7 high (clock / 132)
//
//  All four voices are worked out one after the other once per sample. The
//  ROM is slow (SDRAM), so every byte is asked for and waited for; there are
//  about 2980 clocks for a sample, and at most ten bytes are needed.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module okim6295
(
	input             clk,
	input             reset,
	input             cen,          // 2 MHz

	input             wr,           // one clock
	input       [7:0] din,
	output      [7:0] dout,

	output reg        rom_rd,       // stays until rom_ok
	output reg [17:0] rom_addr,
	input       [7:0] rom_q,
	input             rom_ok,       // one clock

	output reg signed [17:0] snd    // sum of the voices, 65536 = full level
);

// ---- step sizes, 16 * 1.1^n ----
function [10:0] step_size(input [5:0] n);
	case (n)
		0: step_size = 16;    1: step_size = 17;    2: step_size = 19;    3: step_size = 21;    4: step_size = 23;    5: step_size = 25;    6: step_size = 28;
		7: step_size = 31;    8: step_size = 34;    9: step_size = 37;   10: step_size = 41;   11: step_size = 45;   12: step_size = 50;   13: step_size = 55;
		14: step_size = 60;   15: step_size = 66;   16: step_size = 73;  17: step_size = 80;   18: step_size = 88;   19: step_size = 97;   20: step_size = 107;
		21: step_size = 118;  22: step_size = 130;  23: step_size = 143; 24: step_size = 157;  25: step_size = 173;  26: step_size = 190;  27: step_size = 209;
		28: step_size = 230;  29: step_size = 253;  30: step_size = 279; 31: step_size = 307;  32: step_size = 337;  33: step_size = 371;  34: step_size = 408;
		35: step_size = 449;  36: step_size = 494;  37: step_size = 544; 38: step_size = 598;  39: step_size = 658;  40: step_size = 724;  41: step_size = 796;
		42: step_size = 876;  43: step_size = 963;  44: step_size = 1060; 45: step_size = 1166; 46: step_size = 1282; 47: step_size = 1411; 48: step_size = 1552;
		default: step_size = 0;
	endcase
endfunction

function [5:0] volume(input [3:0] n);
	case (n)
		0: volume = 6'h20; 1: volume = 6'h16; 2: volume = 6'h10; 3: volume = 6'h0b; 4: volume = 6'h08;
		5: volume = 6'h06; 6: volume = 6'h04; 7: volume = 6'h03; 8: volume = 6'h02; default: volume = 0;
	endcase
endfunction

// ---- voices ----
reg         play  [0:3];
reg  [17:0] pos   [0:3];            // byte address
reg         low   [0:3];            // the low half of the byte is next
reg  [18:0] left  [0:3];            // samples left
reg   [5:0] vol   [0:3];
reg   [5:0] step  [0:3];
reg signed [11:0] sig [0:3];
reg   [7:0] data  [0:3];

assign dout = {4'hF, play[3], play[2], play[1], play[0]};

// ---- commands: a phrase number, then voices and level; or a stop ----
reg         second = 0;
reg   [6:0] phrase, number;        // as written, and of the start that waits
reg   [3:0] start = 0;              // voices waiting for the start and end of the phrase
reg   [3:0] att;

reg   [7:0] div = 0;
reg         tick = 0;
always @(posedge clk) begin
	tick <= 0;
	if (cen) begin
		div <= (div == 8'd131) ? 8'd0 : div + 1'd1;
		tick <= (div == 8'd131);
	end
end

localparam [2:0] IDLE = 0, HEAD = 1, SET = 2, FETCH = 3, CALC = 4, ADD = 5, NEXT = 6;
reg   [2:0] st = IDLE;
reg   [1:0] v;
reg   [2:0] hn;
reg  [17:0] h_start, h_stop;
reg         due = 0;
reg signed [19:0] sum;

wire  [3:0] nib  = low[v] ? data[v][3:0] : data[v][7:4];
wire [10:0] ss   = step_size(step[v]);
wire [12:0] mag  = (nib[2] ? {2'b0, ss} : 13'd0) + (nib[1] ? {3'b0, ss[10:1]} : 13'd0) + (nib[0] ? {4'b0, ss[10:2]} : 13'd0) + {5'b0, ss[10:3]};
wire signed [14:0] nxt = nib[3] ? 15'(sig[v]) - $signed({2'b0, mag}) : 15'(sig[v]) + $signed({2'b0, mag});
wire signed [11:0] sat = (nxt > 15'sd2047) ? 12'sd2047 : (nxt < -15'sd2048) ? -12'sd2048 : nxt[11:0];
wire  [6:0] up   = {1'b0, step[v]} + ((nib[1:0] == 0) ? 7'd2 : (nib[1:0] == 1) ? 7'd4 : (nib[1:0] == 2) ? 7'd6 : 7'd8);
wire signed [18:0] lvl = sig[v] * $signed({1'b0, vol[v]});

integer i;
always @(posedge clk) begin
	if (tick) due <= 1;

	case (st)
	IDLE:
		if (start != 0) begin
			hn <= 0; rom_rd <= 1; rom_addr <= {8'd0, number, 3'd0}; st <= HEAD;
		end else if (due) begin
			due <= 0; v <= 0; sum <= 0; st <= FETCH;
		end

	// first and last address of the phrase
	HEAD: if (rom_ok) begin
		if (hn < 3) h_start <= {h_start[9:0], rom_q}; else h_stop <= {h_stop[9:0], rom_q};
		hn <= hn + 1'd1; rom_addr[2:0] <= hn + 1'd1;
		if (hn == 5) begin rom_rd <= 0; st <= SET; end
	end
	SET: begin
		for (i = 0; i < 4; i = i + 1) if (start[i] && !play[i] && h_start < h_stop) begin
			play[i] <= 1; pos[i] <= h_start; low[i] <= 0; left[i] <= {h_stop - h_start + 18'd1, 1'b0};
			vol[i] <= volume(att); step[i] <= 0; sig[i] <= -12'sd2;
		end
		start <= 0; st <= IDLE;
	end

	// one sample
	FETCH:
		if (rom_rd) begin           // wait for the byte even if the voice is stopped now
			if (rom_ok) begin rom_rd <= 0; data[v] <= rom_q; st <= play[v] ? CALC : NEXT; end
		end
		else if (!play[v]) st <= NEXT;
		else if (low[v]) st <= CALC;
		else begin rom_rd <= 1; rom_addr <= pos[v]; end
	CALC: begin
		sig[v]  <= sat;
		step[v] <= !nib[2] ? (step[v] == 0 ? 6'd0 : step[v] - 1'd1) : (up > 7'd48) ? 6'd48 : up[5:0];
		low[v]  <= ~low[v];
		if (low[v]) pos[v] <= pos[v] + 1'd1;
		left[v] <= left[v] - 1'd1;
		st <= ADD;
	end
	ADD: begin
		sum <= sum + 20'(lvl);
		if (left[v] == 0) play[v] <= 0;
		st <= NEXT;
	end
	NEXT: begin
		v <= v + 1'd1;
		st <= FETCH;
		if (v == 3) begin
			st <= IDLE;
			snd <= (sum > 20'sd65536) ? 18'sd65536 : (sum < -20'sd65536) ? -18'sd65536 : sum[17:0];
		end
	end
	default: st <= IDLE;
	endcase

	if (wr) begin
		if (second) begin
			second <= 0; start <= din[7:4]; att <= din[3:0]; number <= phrase;
		end else if (din[7]) begin
			second <= 1; phrase <= din[6:0];
		end else
			for (i = 0; i < 4; i = i + 1) if (din[3 + i]) play[i] <= 0;
	end

	if (reset) begin
		for (i = 0; i < 4; i = i + 1) play[i] <= 0;
		second <= 0; start <= 0; st <= IDLE; rom_rd <= 0; due <= 0; snd <= 0;
	end
end

endmodule
