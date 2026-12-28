//============================================================================
//  Swinging Singles: speech
//
//  The chip that plays ROMs 5 to 8 is not known, MAME plays none of it. The
//  data explains itself:
//    0010  table of start addresses, two bytes each, high byte first, counted
//          from E000 (the first ROM), so 2000 must be added
//    start 1F, the number of samples in a frame (31)
//    then  frames of 16 bytes: 4 bits size, 31 x 4 bits samples
//          size 1 to 7: a sample is sign and 3 bits, shifted up by size - 1,
//          and added to the one before (8 bit DAC). Size 8: 31 samples of
//          silence, nothing follows. Size F: end.
//  Read this way every phrase ends at its end mark, never leaves 8 bits and
//  comes back to the middle. The rate of 8 kHz is a guess.
//
//  Command, port B of the second AY-3-8910: bits 1 2 phrase 1 to 3, bit 0 low
//  starts it. Port A bit 0 of that chip reads 0 while it plays.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module speech
(
	input                   clk,
	input                   reset,
	input                   ce_8k,         // one sample
	input             [7:0] cmd,
	input                   cmd_on,        // the port is an output
	output reg              busy = 0,

	output reg       [14:0] rom_a = 0,
	input             [7:0] rom_q,
	output reg signed [7:0] sample = 0
);

localparam [2:0] IDLE = 0, HIGH = 1, LOW = 2, SIZE = 3, DATA = 4, REST = 5;
reg  [2:0] st = IDLE;
reg  [2:0] size;
reg  [4:0] left;
reg        half;                                           // 1: lower four bits
reg  [1:0] rdy = 0;                                        // the ROM needs two clocks after a new address
reg  [6:0] hi;

wire [3:0] nib  = half ? rom_q[3:0] : rom_q[7:4];
wire [7:0] step = ({5'd0, nib[2:0]} << size) >> 1;
wire [1:0] number = cmd[2:1] - 2'd1;

always @(posedge clk) begin
	if (rdy != 0) rdy <= rdy - 1'd1;
	else case (st)
		IDLE: if (cmd_on && !cmd[0] && cmd[2:1] != 0) begin
			busy <= 1; st <= HIGH; rom_a <= 15'h10 + {number, 1'b0}; rdy <= 2'd3; sample <= 0;
		end
		HIGH: begin hi <= rom_q[6:0]; rom_a <= rom_a + 1'd1; rdy <= 2'd3; st <= LOW; end
		// the byte 1F at the start is stepped over
		LOW:  begin rom_a <= {hi, rom_q} + 15'h2001; half <= 0; rdy <= 2'd3; st <= SIZE; end
		SIZE: begin
			size <= nib[2:0]; left <= 5'd30;
			if (half) rom_a <= rom_a + 1'd1;
			half <= ~half; rdy <= 2'd3;
			if (nib == 4'hF)      begin st <= IDLE; busy <= 0; end
			else if (nib[3])      st <= REST;
			else                  st <= DATA;
		end
		DATA: if (ce_8k) begin
			sample <= nib[3] ? sample - step : sample + step;
			if (half) rom_a <= rom_a + 1'd1;
			half <= ~half; rdy <= 2'd3;
			left <= left - 1'd1;
			if (left == 0) st <= SIZE;
		end
		default: if (ce_8k) begin
			left <= left - 1'd1;
			if (left == 0) st <= SIZE;
		end
	endcase
	if (reset) begin st <= IDLE; busy <= 0; sample <= 0; rdy <= 0; end
end

endmodule
