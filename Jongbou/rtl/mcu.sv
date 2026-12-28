//============================================================================
//  The Alpha 8511 of Jongbou, imitated. Its program was never read out.
//
//  The 68000 reaches it by reading and writing 80000-801FF, where each word is
//  one byte of the small processor's own memory. After a read the byte is in the
//  low half of the same word of the work memory; the 68000 is stopped meanwhile.
//
//  What the bytes mean comes from the program of the same chip in Kyros, which
//  exists as a dump. Jongbou uses the same ones:
//    2E  length of one step, in units of 32 clocks of 3 MHz    (Jongbou: 53)
//    20  steps from one timer interrupt to the next            (Jongbou: 4)
//    25  which coin interrupts are wanted                      (Jongbou: all)
//    29  reason of the interrupt: 21 timer, 23 coin 1, 24 coin 2
//    2D  bit 0 turns the picture for player 2
//    FF  version of the chip: FF in Jongbou, 12 in Jongbou 2 and in Kyros
//  So the dial is read 442 times a second. A coin counts when the switch closes,
//  after it was open for 48 steps (27 ms). The 3 MHz were measured on Kyros.
//  Left out: interrupt 22 (credits), which Jongbou throws away.
//
//  mame = 1 is only for comparing: 960 interrupts a second, coins on asking.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mcu
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,
	input             set2,        // Jongbou 2
	input             mame,
	input       [1:0] coin,        // 1 = pressed

	input             rd,          // one clock, 68000 reads 80000-801FF
	input             wr,          // one clock, 68000 writes a low byte there
	input       [7:0] cmd,         // word address
	input       [7:0] din,

	output reg        irq_tick = 0,
	output reg        flip = 0,
	output reg        ram_we = 0,  // low byte of a word of the work memory
	output reg  [7:0] ram_a,
	output reg  [7:0] ram_d
);

reg  [7:0] r20, r21, r25, r29, r2e;

////////////////////   TIMER AND COINS   ////////////////////

reg [16:0] cnt = 0;                // clocks left in this step
reg        step = 0;
reg [15:0] mcnt = 0;               // 960 Hz
reg  [5:0] hold1, hold2;           // steps until the next coin is taken
reg  [2:0] want;                   // interrupts to send: timer, coin 2, coin 1
reg [12:0] gap;                    // time between two of them
reg        seen = 0, clr22 = 0;    // for mame = 1
always @(posedge clk) begin
	irq_tick <= 0; step <= 0;
	if (~pause) begin
		if (cnt == 0) begin step <= 1; cnt <= {r2e, 9'd0} - 17'd1; end
		else cnt <= cnt - 1'd1;
		mcnt <= (mcnt == 16'd49999) ? 16'd0 : mcnt + 1'd1;
		if (gap != 0) gap <= gap - 1'd1;
	end

	if (step) begin
		if (coin[0]) begin
			hold1 <= 6'd48;
			if (hold1 == 0 && r25[1]) want[0] <= 1;
		end
		else if (hold1 != 0) hold1 <= hold1 - 1'd1;
		if (coin[1]) begin
			hold2 <= 6'd48;
			if (hold2 == 0 && r25[2]) want[1] <= 1;
		end
		else if (hold2 != 0) hold2 <= hold2 - 1'd1;
		r21 <= r21 - 1'd1;
		if (r21 == 8'd1 && r20 != 0) begin r21 <= r20; want[2] <= 1; end
	end
	else if (want != 0 && gap == 0 && ~pause) begin
		gap  <= 13'd6000;                          // 0.125 ms
		irq_tick <= ~mame;
		if (want[0])      begin r29 <= 8'h23; want[0] <= 0; end
		else if (want[1]) begin r29 <= 8'h24; want[1] <= 0; end
		else              begin r29 <= 8'h21; want[2] <= 0; end
	end
	if (mame & ~pause & (mcnt == 16'd49999)) irq_tick <= 1;

////////////////////   68000   ////////////////////

	ram_we <= 0; clr22 <= 0;
	if (rd) begin
		ram_a <= cmd;
		if (cmd == 8'h29) begin
			ram_we <= 1;
			ram_d  <= mame ? 8'h21 : r29;
			if (mame) begin
				if (coin == 0) seen <= 0;
				else if (~seen) begin
					ram_d <= coin[0] ? 8'h23 : 8'h24;
					seen  <= 1;
					clr22 <= 1;
				end
			end
		end
		if (cmd == 8'hFF) begin
			ram_we <= 1;
			ram_d  <= set2 ? 8'h12 : 8'hFF;
		end
	end
	if (clr22) begin ram_we <= 1; ram_a <= 8'h22; ram_d <= 8'h00; end
	if (wr) case (cmd)
		8'h20: r20 <= din;
		8'h25: r25 <= din;
		8'h2D: flip <= din[0];
		8'h2E: r2e <= din;
		default: ;
	endcase

	if (reset) begin
		r20 <= 8'h40; r21 <= 0; r25 <= 0; r29 <= 0; r2e <= 8'h5E; flip <= 0;
		cnt <= 0; mcnt <= 0; step <= 0; hold1 <= 0; hold2 <= 0; want <= 0; gap <= 0;
		seen <= 0; ram_we <= 0; clr22 <= 0; irq_tick <= 0;
	end
end

endmodule
