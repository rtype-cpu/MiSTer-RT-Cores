//============================================================================
//  OKI MSM6295: four voices of 4 bit ADPCM
//
//  cen is the chip's clock; with pin 7 high a sample takes 132 of them. The ROM
//  outside answers with 8 bytes at a time, which is one entry of the phrase
//  table or 16 samples.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module oki6295
(
	input             clk,
	input             reset,
	input             cen,

	input             wr,          // one clock
	input       [7:0] din,
	output      [7:0] dout,

	output reg        rom_req = 0, // stays until rom_ok
	output reg [17:3] rom_addr,
	input      [63:0] rom_q,
	input             rom_ok,

	output reg signed [15:0] audio = 0
);

localparam [2:0] S_IDLE = 0, S_LOAD = 1, S_FETCH = 2, S_MIX = 3, S_CALC = 4, S_ADD = 5, S_END = 6;
reg  [2:0] st = S_IDLE;
reg  [1:0] k = 0;
reg  [3:0] on = 0;
assign dout = {4'hF, on};

reg  [7:0] div = 0;
reg        sample = 0;
always @(posedge clk) begin
	sample <= 0;
	if (cen) begin
		div <= div + 1'd1;
		if (div == 8'd131) begin div <= 0; sample <= 1; end
	end
	if (reset) div <= 0;
end

////////////////////   COMMANDS   ////////////////////

reg        second = 0;
reg  [6:0] phrase = 0;
reg  [3:0] todo = 0, vol_n = 0, stop = 0;        // voices to start, voices to stop
always @(posedge clk) begin
	stop <= 0;
	if (st == S_LOAD && rom_ok) todo[k] <= 0;
	if (st == S_IDLE && todo[k] && on[k]) todo[k] <= 0;   // a busy voice is not started again
	if (wr) begin
		if (second) begin second <= 0; todo <= din[7:4]; vol_n <= din[3:0]; end
		else if (din[7]) begin second <= 1; phrase <= din[6:0]; end
		else stop <= din[6:3];
	end
	if (reset) begin second <= 0; todo <= 0; end
end

////////////////////   VOICES   ////////////////////

reg [18:0] pos[0:3];                             // in nibbles
reg [18:0] left[0:3];                            // nibbles to go
reg [63:0] data[0:3];
reg  [3:0] have = 0;                             // the 8 bytes at pos are here
reg signed [11:0] sig[0:3];
reg  [5:0] idx[0:3];
reg  [5:0] vol[0:3];

function [5:0] volume(input [3:0] n);
	case (n)
		0: volume = 6'h20; 1: volume = 6'h16; 2: volume = 6'h10; 3: volume = 6'h0B; 4: volume = 6'h08;
		5: volume = 6'h06; 6: volume = 6'h04; 7: volume = 6'h03; 8: volume = 6'h02; default: volume = 6'h00;
	endcase
endfunction

// 16 x 1.1 ^ n
reg [10:0] size;
always @* case (idx[k])
	 0: size = 16;   1: size = 17;   2: size = 19;   3: size = 21;   4: size = 23;   5: size = 25;   6: size = 28;
	 7: size = 31;   8: size = 34;   9: size = 37;  10: size = 41;  11: size = 45;  12: size = 50;  13: size = 55;
	14: size = 60;  15: size = 66;  16: size = 73;  17: size = 80;  18: size = 88;  19: size = 97;  20: size = 107;
	21: size = 118; 22: size = 130; 23: size = 143; 24: size = 157; 25: size = 173; 26: size = 190; 27: size = 209;
	28: size = 230; 29: size = 253; 30: size = 279; 31: size = 307; 32: size = 337; 33: size = 371; 34: size = 408;
	35: size = 449; 36: size = 494; 37: size = 544; 38: size = 598; 39: size = 658; 40: size = 724; 41: size = 796;
	42: size = 876; 43: size = 963; 44: size = 1060; 45: size = 1166; 46: size = 1282; 47: size = 1411; default: size = 1552;
endcase

reg        tick = 0;
wire [3:0] nib = data[k][{pos[k][3:0] ^ 4'd1, 2'b00} +: 4];
wire [12:0] diff = {2'd0, size >> 3} + (nib[2] ? {2'd0, size} : 13'd0) + (nib[1] ? {2'd0, size >> 1} : 13'd0) + (nib[0] ? {2'd0, size >> 2} : 13'd0);
reg signed [13:0] next;
reg  [3:0] nib_r;
reg signed [17:0] acc;
wire signed [17:0] part = 18'(($signed({{7{sig[k][11]}}, sig[k]}) * $signed({13'd0, vol[k]})) >>> 1);
wire signed [6:0] idx_n = $signed({1'b0, idx[k]}) + (nib_r[2] ? $signed({4'd0, nib_r[1:0], 1'b0}) + 7'sd2 : -7'sd1);
wire [17:0] t_start = {rom_q[1:0], rom_q[15:8], rom_q[23:16]};
wire [17:0] t_stop  = {rom_q[25:24], rom_q[39:32], rom_q[47:40]};

always @(posedge clk) begin
	if (sample) tick <= 1;
	case (st)
		S_IDLE:
			if (todo[k] & ~on[k]) begin rom_req <= 1; rom_addr <= {8'd0, phrase}; st <= S_LOAD; end
			else if (on[k] & ~have[k]) begin rom_req <= 1; rom_addr <= pos[k][18:4]; st <= S_FETCH; end
			else if (tick && !(on & ~have) && k == 0) begin tick <= 0; acc <= 0; st <= S_MIX; end
			else k <= k + 1'd1;
		S_LOAD: if (rom_ok) begin
			rom_req <= 0; st <= S_IDLE;
			if (t_start < t_stop) begin
				on[k] <= 1; have[k] <= 0; pos[k] <= {t_start, 1'b0}; left[k] <= {t_stop - t_start + 1'd1, 1'b0};
				sig[k] <= 0; idx[k] <= 0; vol[k] <= volume(vol_n);
			end
		end
		S_FETCH: if (rom_ok) begin rom_req <= 0; st <= S_IDLE; data[k] <= rom_q; have[k] <= 1; end
		// one sample of each voice
		S_MIX:
			if (on[k]) begin next <= nib[3] ? $signed({{2{sig[k][11]}}, sig[k]}) - $signed({1'b0, diff}) : $signed({{2{sig[k][11]}}, sig[k]}) + $signed({1'b0, diff}); nib_r <= nib; st <= S_CALC; end
			else begin k <= k + 1'd1; if (k == 2'd3) st <= S_END; end
		S_CALC: begin
			sig[k] <= (next > 14'sd2047) ? 12'sd2047 : (next < -14'sd2048) ? -12'sd2048 : next[11:0];
			idx[k] <= (idx_n < 0) ? 6'd0 : (idx_n > 7'sd48) ? 6'd48 : idx_n[5:0];
			st <= S_ADD;
		end
		S_ADD: begin
			acc <= acc + part;
			pos[k] <= pos[k] + 1'd1; left[k] <= left[k] - 1'd1;
			if (&pos[k][3:0]) have[k] <= 0;
			if (left[k] == 19'd1) on[k] <= 0;
			k <= k + 1'd1; st <= (k == 2'd3) ? S_END : S_MIX;
		end
		S_END: begin audio <= (acc > 18'sd32767) ? 16'sh7FFF : (acc < -18'sd32768) ? 16'sh8000 : acc[15:0]; st <= S_IDLE; end
		default: st <= S_IDLE;
	endcase
	for (int i = 0; i < 4; i++) if (stop[i]) on[i] <= 0;
	if (reset) begin on <= 0; have <= 0; rom_req <= 0; st <= S_IDLE; k <= 0; tick <= 0; audio <= 0; end
end

endmodule
