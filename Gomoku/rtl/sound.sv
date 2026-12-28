//============================================================================
//  Gomoku Narabe Renju sound
//
//  Four voices share one adder, 16 steps each (PROM 9K has the strobes of two
//  times 16 steps, for voices 0-2 and for voice 3), 48000 rounds a second.
//  Two RAMs of 32 x 4 bits, 8 for each voice:
//
//           0-5                         6
//  6000     added in each round         waveform
//  6800     phase, 24 bits              volume
//
//  Phase bits 11 up count half bytes in ROM 3C, high half first. Voices 0-2
//  repeat 32 bytes, voice 3 runs through the ROM (the numbers one to five and
//  the click of a stone) until it finds FF. Latch output 7 at 0 makes it ready
//  for the next sample. The program writes a start address in the phase.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,
	input             step,        // 3.072 MHz
	input             reset,
	input             as_mame,     // simulation: voice 3 as MAME guesses it, 12 bits added

	input             rom_wr,
	input      [11:0] rom_addr,
	input       [7:0] rom_data,

	input             wr_add,      // 6000
	input             wr_phase,    // 6800
	input       [4:0] addr,
	input       [3:0] data,
	input             enable,      // latch 6
	input             arm_n,       // latch 7

	output reg signed [15:0] audio
);

reg [23:0] add[0:3];
reg [23:0] phase[0:3];
reg  [3:0] wave[0:3], volume[0:3];
reg        ended = 1;
reg  [3:0] page;       // MAME's rule for voice 3

reg  [5:0] slot = 0;
wire [1:0] n = slot[5:4];
wire [3:0] s = slot[3:0];

wire       last = (n == 2'd3);
reg [11:0] rom_a;
wire [7:0] rom_q;
dpram #(12, 8) rom_3c (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(), .b_addr(rom_a), .b_dout(rom_q));

wire [23:0] inc = !as_mame ? add[n] : last ? ((page < 4'd12) ? 24'd192 : 24'd384) : {12'd0, add[n][11:0]};
wire  [3:0] vol = (as_mame && last) ? 4'd8 : volume[n];
wire        off = as_mame ? (vol == 0 || inc == 0) : ~enable;

wire        [3:0] nibble = phase[n][11] ? rom_q[3:0] : rom_q[7:4];
wire signed [4:0] level  = {1'b0, nibble} - 5'sd8;
reg  signed [9:0] product, sum;

integer i;
always @(posedge clk) begin
	if (step) begin
		slot <= slot + 1'd1;
		case (s)
			4'd0: if (!(as_mame && off)) phase[n] <= phase[n] + inc;
			4'd2: rom_a <= !last ? {3'd0, wave[n], phase[n][16:12]} : phase[n][23:12] + (as_mame ? {page, 8'd0} : 12'd0);
			4'd4: if (last && rom_q == 8'hFF && (as_mame || arm_n)) ended <= 1;
			4'd5: product <= (off || (last && ended)) ? 10'sd0 : level * $signed({1'b0, vol});
			4'd6: sum <= (n == 0) ? product : sum + product;
			4'd7: if (last) audio <= {sum, 6'd0};
			default: ;
		endcase
	end

	if (wr_add) begin
		if (addr[2:0] < 3'd6)  add[addr[4:3]][{addr[2:0], 2'b00} +: 4] <= data;
		if (addr[2:0] == 3'd6) wave[addr[4:3]] <= data;
	end
	if (wr_phase) begin
		if (addr[2:0] < 3'd6 && !as_mame) phase[addr[4:3]][{addr[2:0], 2'b00} +: 4] <= data;
		if (addr[2:0] == 3'd6) volume[addr[4:3]] <= data;
		if (addr == 5'h1D && as_mame) begin page <= data; phase[3] <= 0; ended <= (data == 0); end
	end
	if (!as_mame && !arm_n) ended <= 0;

	if (reset) begin
		for (i = 0; i < 4; i = i + 1) begin add[i] <= 0; phase[i] <= 0; wave[i] <= 0; volume[i] <= 0; end
		ended <= 1; page <= 0;
	end
end

endmodule
