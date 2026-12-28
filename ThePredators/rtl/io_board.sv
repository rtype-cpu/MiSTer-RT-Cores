//============================================================================
//  The Predators: input board. An 8035 reads the controls of Hawk directly and
//  those of the other three over serial lines, filters the buttons and collects
//  presses until the 68000 has read them.
//
//  The program that sends from the other stations is not known. As in MAME,
//  their packets of seven bytes are made here, ready whenever the 8035 asks.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module io_board
(
	input             clk,
	input             cen,          // machine cycle, 2 MHz / 15
	input             rst,

	output     [11:0] rom_a,
	input       [7:0] rom_d,

	input      [31:0] stick,        // four stations: {Y code, X code}
	input      [31:0] btn,          // slam, coins, -, thrust, pod, fire

	input             host_rd,      // the 68000 reads: asks for the next sample
	input       [2:0] host_a,
	output      [7:0] host_q
);

wire [7:0] io_a, io_do;
reg  [7:0] io_di;
wire       io_rd, io_wr;
reg        request;

i8035 cpu
(
	.clk(clk), .cen(cen), .rst(rst), .rom_a(rom_a), .rom_d(rom_d),
	.p1_i(stick[7:0]), .p2_i(btn[7:0] | 8'h0F), .p1_o(), .p2_o(), .t0(1'b1), .t1(request), .int_n(1'b1),
	.io_a(io_a), .io_do(io_do), .io_di(io_di), .io_rd(io_rd), .io_wr(io_wr), .pc_o()
);

reg  [7:0] pend[0:8], latch[0:7];
assign host_q = latch[host_a];

// serial receivers: 0 Falcon (8, 9), 1 Eagle (4, 5), 2 Condor (0, 1)
reg  [7:0] mode, command;
reg        want_mode;
reg  [2:0] pos[0:2];
reg  [2:0] idle;
reg [15:0] hold[0:2];
wire [1:0] ch = 2'd2 - io_a[3:2];
wire       serial = io_a[7:4] == 0 && io_a[3:2] != 2'd3 && !io_a[1];
wire       enabled = mode[1:0] != 0 && command[2];
wire [15:0] live = ch == 0 ? {btn[15:8], stick[15:8]} : ch == 1 ? {btn[23:16], stick[23:16]} : {btn[31:24], stick[31:24]};
wire [15:0] val  = pos[ch] == 0 ? live : hold[ch];
wire  [3:0] nsum = val[3:0] + val[7:4] + val[11:8] + val[15:12];
reg   [3:0] nib;

always @* begin
	case (pos[ch])
		0: nib = val[3:0];
		1: nib = val[11:8];
		3: nib = val[7:4];
		4: nib = val[15:12];
		6: nib = -nsum;
		default: nib = 0;
	endcase
	io_di = 8'hFF;
	if (io_a == 8'h0C) io_di = {4'd0, btn[3:0]};
	else if (serial && io_a[0]) io_di = {6'b000001, enabled & ~idle[ch], 1'b1};
	else if (serial && enabled) io_di = {1'b0, pos[ch], nib};
end

integer i;
always @(posedge clk) begin
	if (host_rd) request <= 1;

	if (io_rd && serial) begin
		if (io_a[0]) idle[ch] <= 0;
		else if (enabled) begin
			hold[ch] <= val;
			pos[ch]  <= pos[ch] == 3'd6 ? 3'd0 : pos[ch] + 1'd1;
			idle[ch] <= pos[ch] == 3'd6;
		end
	end

	if (io_wr) begin
		if (io_a <= 8'h08) pend[io_a[3:0]] <= io_do;
		if (io_a == 8'h08) begin
			for (i = 0; i < 8; i = i + 1) latch[i] <= pend[i];
			request <= 0;
		end
		if (io_a == 8'h0C) case (io_do)
			8'h22: pos[0] <= 0;
			8'h26: pos[1] <= 0;
			8'h2A: pos[2] <= 0;
			default: ;
		endcase
		if (io_a == 8'h0D) begin
			if (want_mode) begin mode <= io_do; want_mode <= 0; end
			else if (io_do[6]) begin
				want_mode <= 1; command <= 0; idle <= 0;
				for (i = 0; i < 3; i = i + 1) pos[i] <= 0;
			end
			else command <= io_do;
		end
	end

	if (rst) begin
		request <= 1; mode <= 0; command <= 0; want_mode <= 1; idle <= 0;
		for (i = 0; i < 3; i = i + 1) begin pos[i] <= 0; hold[i] <= 0; end
		for (i = 0; i < 9; i = i + 1) pend[i] <= 0;
		for (i = 0; i < 8; i = i + 1) latch[i] <= 0;
	end
end

endmodule
