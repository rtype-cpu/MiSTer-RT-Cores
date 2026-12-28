//============================================================================
//  Nichibutsu 1412M2, as used by the sound program of Mighty Guy
//
//  Three things: it reads its own ROM and decodes the bytes (this is the
//  protection: music and effects are stored that way), it counts the tempo of
//  the music, and it plays samples from the ROM to a D/A converter.
//
//  No data sheet is known. What each register does was found by others from
//  the game programs (MAME, nb1412m2.cpp). The two rates are MAME's estimates,
//  not measured on a board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module nb1412m2
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	input             sel_wr,      // one clock each: register number, value
	input             reg_wr,
	input       [7:0] din,
	output reg  [7:0] dout,

	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	output reg  [7:0] dac
);

reg  [7:0] sel;
reg [15:0] src, key, dac_start;
reg [14:0] dac_a;
reg  [7:0] r90, r92, r94, ra[0:3];
reg  [1:0] rate;                   // rate - 1
reg        flag, playing;

////////////////////   ROM   ////////////////////

// Read in turns: byte, key, sample
reg   [2:0] turn = 0;
reg   [7:0] src_d, key_d, dac_d;
wire  [7:0] q;
wire [14:0] rom_a = (turn[2:1] == 2'd0) ? {2'b00, src[12:0]} : (turn[2:1] == 2'd1) ? key[14:0] : dac_a;
rom #(15) prot_rom (.clk(clk), .we(rom_wr), .waddr(rom_addr), .din(rom_data), .addr(rom_a), .dout(q));
always @(posedge clk) begin
	turn <= (turn == 3'd5) ? 3'd0 : turn + 1'd1;
	case (turn)
		3'd1: src_d <= q;
		3'd3: key_d <= q;
		3'd5: dac_d <= q;
		default: ;
	endcase
end

////////////////////   REGISTERS   ////////////////////

always @(posedge clk) case (sel)
	8'h37: dout <= src_d + key_d - 8'h43;
	8'h41: dout <= {7'd0, flag};
	8'h90: dout <= r90;
	8'h92: dout <= r92;
	8'h94: dout <= r94;
	8'hA0, 8'hA1, 8'hA2, 8'hA3: dout <= ra[sel[1:0]];
	default: dout <= 8'h00;
endcase

// 4 MHz / 8960 x rate for the tempo, 4 MHz / 3072 x rate for the samples
wire [16:0] tempo_len = (rate == 2'd0) ? 17'd107520 : (rate == 2'd1) ? 17'd53760 : (rate == 2'd2) ? 17'd35840 : 17'd26880;
wire [15:0] dac_len   = (rate == 2'd0) ? 16'd36864  : (rate == 2'd1) ? 16'd18432 : (rate == 2'd2) ? 16'd12288 : 16'd9216;

reg         counting;
reg  [16:0] tempo;
reg  [15:0] dac_cnt, dac_per;

always @(posedge clk) begin
	if (~pause) begin
		if (counting) begin
			tempo <= tempo - 1'd1;
			if (tempo == 17'd1) begin flag <= 1; counting <= 0; end
		end
		if (playing) begin
			dac_cnt <= dac_cnt - 1'd1;
			if (dac_cnt == 16'd1) begin
				dac_cnt <= dac_per;
				dac     <= dac_d;
				dac_a   <= dac_a + 1'd1;
				if (dac_d == 8'h80) playing <= 0;      // end mark
			end
		end
	end

	if (sel_wr) sel <= din;
	if (reg_wr) case (sel)
		8'h11: if (din == 0) playing <= 0;
		8'h18: rate <= din[5:4];
		8'h32: if (din == 8'd2) begin playing <= 1; dac_a <= dac_start[14:0]; dac_cnt <= dac_len; dac_per <= dac_len; end
		8'h33: src[15:8] <= din;
		8'h34: src[7:0]  <= din;
		8'h35: key[15:8] <= din;
		8'h36: key[7:0]  <= din;
		8'h40: begin counting <= 1; tempo <= tempo_len; end
		8'h41: begin counting <= 0; flag <= 0; end
		8'h51: dac_start[15:8] <= din;
		8'h52: dac_start[7:0]  <= din;
		8'h90: r90 <= din;
		8'h92: r92 <= din;
		8'h94: r94 <= din;
		8'hA0, 8'hA1, 8'hA2, 8'hA3: ra[sel[1:0]] <= din;
		default: ;
	endcase

	if (reset) begin
		sel <= 8'hFF; src <= 0; key <= 0; dac_start <= 0; dac_a <= 0; rate <= 2'd1; r90 <= 8'h18; r92 <= 0; r94 <= 0;
		flag <= 0; playing <= 0; counting <= 0; dac <= 8'h80;
	end
end

endmodule
