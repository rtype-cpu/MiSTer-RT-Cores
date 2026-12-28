//============================================================================
//  Nichibutsu eight voice sound circuit
//
//  Every voice plays 4 bit samples from ROM: a short wave of 32 steps that
//  repeats, or a long sample that plays once and ends with an FFh byte.
//  Two PROMs turn sample and volume into the level.
//
//  Registers, one nibble each, voice n at 8n:
//    0-2 pitch   3 wave   5 long sample, high part   7 volume
//    2005h + 8n  long sample, low part. A write to 2000h + 8n starts it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,
	input             ce_pix,      // 6.144 MHz
	input             run,
	input             reset,

	input      [13:0] addr,
	input       [7:0] din,
	input             wr,          // one clock

	output reg [13:0] rom_a,       // samples
	input       [7:0] rom_q,
	output reg  [7:0] mul_a,       // {volume, sample}
	input       [7:0] mul_q,

	output reg signed [15:0] audio
);

reg [11:0] freq[8];
reg  [3:0] vol[8], wave[8], bank[8], num[8];
reg [25:0] acc[8];                 // 15 bits step, 11 bits fraction
reg  [7:0] playing;

reg  [6:0] cnt = 0;                // 128 pixel clocks for one sample, 48 kHz
wire [2:0] n    = cnt[6:4];
wire [3:0] slot = cnt[3:0];
always @(posedge clk) if (ce_pix && run) cnt <= cnt + 1'd1;
wire step = ce_pix & run;

wire       once   = (bank[n] != 0);
wire       active = (vol[n] != 0) && (freq[n] != 0);
wire [2:0] rn = addr[5:3];
reg        low, silent;
reg signed [12:0] sum;

integer i;
always @(posedge clk) begin
	if (step) case (slot)
		4'd0: begin
			if (active) acc[n] <= acc[n] + freq[n];
			if (n == 0) sum <= 0;
		end
		4'd1: begin
			rom_a <= once ? {bank[n][2:0], num[n], 7'd0} + acc[n][25:12] : {6'd0, wave[n], acc[n][15:12]};
			low   <= acc[n][11];
		end
		4'd3: begin
			silent <= !active || (once && (!playing[n] || rom_q == 8'hFF));
			if (active && once && rom_q == 8'hFF) playing[n] <= 0;
			mul_a  <= {vol[n], low ? rom_q[3:0] : rom_q[7:4]};
		end
		4'd5: if (!silent) sum <= sum + $signed({~mul_q[7], mul_q[6:0]});   // the PROMs count from 80h
		4'd7: if (n == 3'd7) audio <= {sum[10:0], 5'd0};
		default: ;
	endcase

	if (wr) begin
		if (addr[13:6] == 8'h00) case (addr[2:0])
			3'd0: freq[rn][3:0]  <= din[3:0];
			3'd1: freq[rn][7:4]  <= din[3:0];
			3'd2: freq[rn][11:8] <= din[3:0];
			3'd3: wave[rn] <= din[3:0];
			3'd5: begin bank[rn] <= din[3:0]; if (din[3:0] == 0) playing[rn] <= 0; end
			3'd7: vol[rn] <= din[3:0];
			default: ;
		endcase
		if (addr[13] && addr[2:0] == 3'd5) num[rn] <= din[3:0];
		if (addr[13] && bank[rn] != 0) begin acc[rn] <= 0; playing[rn] <= 1; end
	end

	if (reset) begin
		playing <= 0;
		for (i = 0; i < 8; i = i + 1) begin
			freq[i] <= 0; vol[i] <= 0; wave[i] <= 0; bank[i] <= 0; num[i] <= 0; acc[i] <= 0;
		end
	end
end

endmodule
