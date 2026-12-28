//============================================================================
//  Motorola MC68705P3 / P5 microcontroller
//
//  6805 processor (HMOS), 112 bytes of RAM, ports A, B (8 bits) and C (4 bits),
//  timer with prescaler, 2 KB of program memory outside of this module.
//  "ce" is one processor cycle: the clock at EXTAL divided by 4.
//
//  Every instruction takes the number of cycles in Motorola's tables. An operand
//  is read in the cycle after its address is complete, a write happens in the
//  last cycle. At least 16 clocks are needed from one "ce" to the next.
//
//  Not in here: programming the EPROM, the bootstrap program, the A/D converter
//  and port D of the bigger parts.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module m68705p
(
	input             clk,
	input             ce,
	input             reset,

	output reg [10:0] rom_a,        // read with one clock delay
	input       [7:0] rom_d,
	input       [7:0] mor,          // mask options, the byte at 784

	input             int_n,        // latched on the falling edge
	input             timer_in,

	input       [7:0] pa_in,
	output      [7:0] pa_out,       // 1 where the pin is an input: port A has pull-ups
	input       [7:0] pb_in,
	output reg  [7:0] pb_out,
	output reg  [7:0] pb_oe,
	input       [3:0] pc_in,
	output reg  [3:0] pc_out,
	output reg  [3:0] pc_oe
);

////////////////////   REGISTERS   ////////////////////

reg  [7:0] A, X;
reg [10:0] PC;
reg  [4:0] S;                         // 60-7F
reg        H, I, N, Z, C;
wire [7:0] CC = {3'b111, H, I, N, Z, C};

reg  [7:0] op, m, r;
reg [10:0] ea;
reg  [3:0] cyc;                       // cycles since the start of the instruction
reg        int_seq;                   // this is an interrupt, not an instruction
reg  [1:0] vec;                       // 0 timer, 1 INT pin, 2 SWI
reg  [4:0] st;

////////////////////   MEMORY   ////////////////////

reg [7:0] ram[0:127] /*verilator public_flat_rw*/;
reg [7:0] ram_q;
reg [7:0] pa_l, pa_oe;
reg       we;
reg [7:0] wd;
wire      io = (rom_a[10:4] == 0);
wire      in_ram = (rom_a[10:7] == 0) & ~io;

always @(posedge clk) begin
	if (we & in_ram) ram[rom_a[6:0]] <= wd;
	ram_q <= ram[rom_a[6:0]];
end

assign pa_out = pa_l | ~pa_oe;

reg [7:0] tdr, tcr;
reg [6:0] pre;
reg [7:0] q;
always @* begin
	q = rom_d;
	if (in_ram) q = ram_q;
	if (io) case (rom_a[3:0])
		0:       q = (pa_l & pa_oe) | (pa_in & ~pa_oe);
		1:       q = (pb_out & pb_oe) | (pb_in & ~pb_oe);
		2:       q = {4'hF, (pc_out & pc_oe) | (pc_in & ~pc_oe)};
		8:       q = tdr;
		9:       q = mor[6] ? {tcr[7:6], 6'h3F} : {tcr[7:4], 1'b0, tcr[2:0]};
		default: q = 8'hFF;
	endcase
end

////////////////////   TIMER   ////////////////////

// source: 0 clock, 1 clock while the pin is high, 2 none, 3 falling edges of the pin
wire [1:0] tsrc = mor[6] ? mor[5:4] : tcr[5:4];
wire [2:0] tps  = mor[6] ? mor[2:0] : tcr[2:0];
reg        tin_l;
wire       tick = ce & ((tsrc == 0) | (tsrc == 1 & timer_in) | (tsrc == 3 & tin_l & ~timer_in));
wire [6:0] pmask = 7'h7F >> (3'd7 - tps);
wire       tdec = tick & ((pre & pmask) == pmask);
wire       tmr_int = tcr[7] & ~tcr[6];

always @(posedge clk) begin
	if (ce) tin_l <= timer_in;
	if (tick) pre <= pre + 1'd1;
	if (tdec) begin
		tdr <= tdr - 1'd1;
		if (tdr == 8'd1) tcr[7] <= 1;
	end
	if (we & io) begin
		if (rom_a[3:0] == 8) tdr <= wd;
		if (rom_a[3:0] == 9) begin
			tcr <= {tcr[7] & wd[7], wd[6:4], 1'b0, wd[2:0]};
			if (wd[3]) pre <= 0;
		end
	end
	if (reset) begin tdr <= 8'hFF; pre <= 7'h7F; tcr <= 8'h77; end
end

////////////////////   PORTS, INTERRUPT PIN   ////////////////////

reg int_l, int_req, int_ack;
always @(posedge clk) begin
	int_l <= int_n;
	if (int_ack) int_req <= 0;
	if (int_l & ~int_n) int_req <= 1;
	if (we & io) case (rom_a[3:0])
		0: pa_l   <= wd;
		1: pb_out <= wd;
		2: pc_out <= wd[3:0];
		4: pa_oe  <= wd;
		5: pb_oe  <= wd;
		6: pc_oe  <= wd[3:0];
		default: ;
	endcase
	if (reset) begin int_req <= 0; int_l <= 1; pa_oe <= 0; pb_oe <= 0; pc_oe <= 0; pa_l <= '1; pb_out <= '1; pc_out <= '1; end
end

////////////////////   INSTRUCTIONS   ////////////////////

wire [3:0] hi = op[7:4], lo = op[3:0];
wire       rmw    = (hi >= 4'h3 && hi <= 4'h7);
wire       regop  = (hi >= 4'hA);
wire       store  = regop && hi != 4'hA && (lo == 4'h7 || lo == 4'hF);
wire       is_jmp = regop && (lo == 4'hC);
wire       is_jsr = regop && (lo == 4'hD);

// cycles of the instruction
reg [3:0] len;
always @* begin
	case (hi)
		4'h0: len = 10;
		4'h1: len = 7;
		4'h2, 4'h4, 4'h5: len = 4;
		4'h3, 4'h7: len = 6;
		4'h6: len = 7;
		4'h8: len = (lo == 0) ? 4'd9 : (lo == 1) ? 4'd6 : (lo == 3) ? 4'd11 : 4'd2;
		4'h9: len = 2;
		4'hA: len = (lo == 4'hD) ? 4'd8 : 4'd2;
		4'hB, 4'hF: len = 4;
		4'hC, 4'hE: len = 5;
		4'hD: len = 6;
	endcase
	if (hi >= 4'hB) begin
		if (is_jmp) len = len - 1'd1;
		if (is_jsr) len = len + 2'd3;
		if (store)  len = len + 1'd1;
	end
	if (int_seq) len = 11;
end

// the cycle in which the operand is read
wire [3:0] rd_cyc = (hi == 4'hD) ? 4'd4 : (hi == 4'hC || hi == 4'hE || hi == 4'h6) ? 4'd3 : 4'd2;

reg [8:0] alu;
reg       ah, an, az, ac;             // results for the flags
reg       wr_a, wr_x;
always @* begin
	{ah, ac} = {H, C};
	alu = {1'b0, m};
	wr_a = 0; wr_x = 0;
	if (rmw) begin
		case (lo)
			4'h0: begin alu = 9'd0 - m; ac = alu[8]; end
			4'h3: begin alu = {1'b0, ~m}; ac = 1; end
			4'h4: begin alu = {2'b0, m[7:1]}; ac = m[0]; end
			4'h6: begin alu = {1'b0, C, m[7:1]}; ac = m[0]; end
			4'h7: begin alu = {1'b0, m[7], m[7:1]}; ac = m[0]; end
			4'h8: begin alu = {m, 1'b0}; ac = m[7]; end
			4'h9: begin alu = {m, C}; ac = m[7]; end
			4'hA: alu = m - 1'd1;
			4'hC: alu = m + 1'd1;
			4'hF: alu = 0;
			default: ;                    // TST
		endcase
		wr_a = (hi == 4'h4); wr_x = (hi == 4'h5);
	end
	else case (lo)
		4'h0: begin alu = A - m;     ac = alu[8]; wr_a = 1; end
		4'h1: begin alu = A - m;     ac = alu[8]; end
		4'h2: begin alu = A - m - C; ac = alu[8]; wr_a = 1; end
		4'h3: begin alu = X - m;     ac = alu[8]; end
		4'h4: begin alu = A & m; wr_a = 1; end
		4'h5: alu = A & m;
		4'h6: wr_a = 1;
		4'h7: alu = A;
		4'h8: begin alu = A ^ m; wr_a = 1; end
		4'h9: begin alu = A + m + C; ac = alu[8]; ah = A[4] ^ m[4] ^ alu[4]; wr_a = 1; end
		4'hA: begin alu = A | m; wr_a = 1; end
		4'hB: begin alu = A + m;     ac = alu[8]; ah = A[4] ^ m[4] ^ alu[4]; wr_a = 1; end
		4'hE: wr_x = 1;
		4'hF: alu = X;
		default: ;
	endcase
	an = alu[7]; az = (alu[7:0] == 0);
end
wire illegal_rmw = rmw && (lo == 1 || lo == 2 || lo == 5 || lo == 4'hB || lo == 4'hE);

reg take;
always @* begin
	case (op[3:1])
		0: take = 1;
		1: take = ~(C | Z);
		2: take = ~C;
		3: take = ~Z;
		4: take = ~H;
		5: take = ~N;
		6: take = ~I;
		7: take = ~int_l;
	endcase
	if (op[0]) take = ~take;
end

////////////////////   SEQUENCE   ////////////////////

localparam [4:0] RST0 = 0, RST1 = 1, RST2 = 2, RST3 = 3, START = 4, OP1 = 5, OP2 = 6, ARG = 7, ARG1 = 8, ARG2 = 9, ARGB = 10, ARGC = 11,
	RDW = 12, RD1 = 13, RD2 = 14, BTB1 = 15, BTB2 = 16, FIN = 17, PUSH = 18, PUSHB = 19, PULL = 20, PULL1 = 21, PULL2 = 22, VEC1 = 23, VEC2 = 24, VEC3 = 25, VEC4 = 26;

reg  [2:0] k;                         // byte on the stack
reg  [7:0] ah8;                       // high byte of a word
wire       last = ce & (cyc == len - 1'd1);
wire [10:0] rel = PC + {{3{m[7]}}, m};
wire [10:0] stack = {6'b000011, S};
wire  [7:0] bitm = 8'd1 << op[3:1];

always @(posedge clk) begin
	we <= 0; int_ack <= 0;
	if (ce) cyc <= cyc + 1'd1;
	case (st)
	RST0: begin rom_a <= 11'h7FE; st <= RST1; end
	RST1: st <= RST2;
	RST2: begin ah8 <= q; rom_a <= 11'h7FF; st <= RST3; end
	RST3: begin st <= VEC4; end

	// the start of an instruction: "ce" that ended the one before was one clock ago
	START: begin
		cyc <= 0; int_seq <= 0;
		if ((int_req | tmr_int) & ~I) begin int_seq <= 1; vec <= {1'b0, int_req}; int_ack <= int_req; k <= 0; st <= FIN; end
		else begin rom_a <= PC; PC <= PC + 1'd1; st <= OP1; end
	end
	OP1: st <= OP2;
	OP2: begin op <= q; st <= ARG; end

	// operand bytes, one in each cycle
	ARG: begin
		m <= (hi == 4'h5) ? X : A;
		ea <= {3'd0, X};
		k <= (lo == 0) ? 3'd0 : 3'd3;
		if (op == 8'h80 || op == 8'h81) st <= PULL;    // RTI, RTS
		else if (hi == 4'h4 || hi == 4'h5 || hi == 4'h8 || hi == 4'h9) st <= FIN;
		else if (hi == 4'h7 || hi == 4'hF) st <= RDW;
		else if (ce) begin rom_a <= PC; PC <= PC + 1'd1; st <= ARG1; end
	end
	ARG1: st <= ARG2;
	ARG2: begin
		m <= q; ah8 <= q;
		ea <= (hi == 4'h6 || hi == 4'hE) ? {3'd0, q} + X : {3'd0, q};
		st <= (hi == 4'h2 || hi == 4'hA) ? FIN : (hi == 4'hC || hi == 4'hD) ? ARGB : RDW;
	end
	ARGB: if (ce) begin rom_a <= PC; PC <= PC + 1'd1; st <= ARGC; end
	ARGC: st <= 27;
	27: begin ea <= {ah8[2:0], q} + ((hi == 4'hD) ? X : 8'd0); st <= RDW; end

	// read the operand
	RDW: if (store | is_jmp | is_jsr) st <= FIN;
		else if (cyc >= rd_cyc) begin rom_a <= ea; st <= RD1; end
	RD1: st <= RD2;
	RD2: begin
		m <= q; st <= FIN;
		if (hi == 4'h0) begin C <= |(q & bitm); r <= {8{|(q & bitm)}}; rom_a <= PC; PC <= PC + 1'd1; st <= BTB1; end
	end
	BTB1: st <= BTB2;
	BTB2: begin m <= q; st <= FIN; end

	// the last cycle
	FIN: if (last) begin
		st <= START;
		if (int_seq) begin st <= PUSH; end
		else case (hi)
			4'h0: if (r[0] != op[0]) PC <= rel;
			4'h1: begin wd <= op[0] ? m & ~bitm : m | bitm; we <= 1; end
			4'h2: if (take) PC <= rel;
			4'h8: begin
				k <= 0;
				if (lo == 3) begin int_seq <= 1; vec <= 2; st <= PUSH; end
			end
			4'h9: case (lo)
				4'h7: X <= A;
				4'h8: C <= 0;
				4'h9: C <= 1;
				4'hA: I <= 0;
				4'hB: I <= 1;
				4'hC: S <= 5'h1F;
				4'hF: A <= X;
				default: ;
			endcase
			default: begin
				if (hi == 4'hA && lo == 4'hD) begin ea <= rel; k <= 0; st <= PUSH; end
				else if (is_jmp) PC <= ea;
				else if (is_jsr) begin k <= 0; st <= PUSH; end
				else if (~illegal_rmw && !(hi == 4'hA && (lo == 4'h7 || lo == 4'hC || lo == 4'hF))) begin
					{H, N, Z, C} <= {ah, an, az, ac};
					if (wr_a) A <= alu[7:0];
					if (wr_x) X <= alu[7:0];
					if (store) rom_a <= ea;
					if (store || ((hi == 4'h3 || hi == 4'h6 || hi == 4'h7) && lo != 4'hD)) begin wd <= alu[7:0]; we <= 1; end
				end
			end
		endcase
	end

	// PC low, PC high, X, A, CC
	PUSH: begin
		rom_a <= stack; S <= S - 1'd1; we <= 1; k <= k + 1'd1;
		case (k)
			0: wd <= PC[7:0];
			1: wd <= {5'h1F, PC[10:8]};
			2: wd <= X;
			3: wd <= A;
			default: wd <= CC;
		endcase
		if (int_seq) begin if (k == 4) st <= VEC1; end
		else if (k == 1) begin PC <= ea; st <= PUSHB; end
	end
	PUSHB: st <= START;
	VEC1: begin
		I <= 1;
		rom_a <= {8'hFF, vec, 1'b0};
		st <= VEC2;
	end
	VEC2: st <= VEC3;
	VEC3: begin ah8 <= q; rom_a[0] <= 1; st <= 28; end
	28: st <= VEC4;
	VEC4: begin PC <= {ah8[2:0], q}; st <= START; end

	PULL: begin S <= S + 1'd1; rom_a <= {6'b000011, S + 5'd1}; st <= PULL1; end
	PULL1: st <= PULL2;
	PULL2: begin
		k <= k + 1'd1; st <= PULL;
		case (k)
			0: {H, I, N, Z, C} <= q[4:0];
			1: A <= q;
			2: X <= q;
			3: PC[10:8] <= q[2:0];
			default: begin PC[7:0] <= q; st <= FIN; end
		endcase
	end
	default: st <= RST0;
	endcase

	if (reset) begin
		st <= RST0; we <= 0; A <= 0; X <= 0; S <= 5'h1F; {H, N, Z, C} <= 0; I <= 1; cyc <= 0; op <= 0; int_seq <= 0; vec <= 0; PC <= 0;
	end
end

endmodule
