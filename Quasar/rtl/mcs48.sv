//============================================================================
//  Intel 8035/8048 family: processor, timer and 64 bytes of memory. The
//  program is outside (rom_addr, rom_data), as with EA high.
//
//  ce is one machine cycle (crystal / 15). Not here: the 8243 expander
//  instructions and ENT0 CLK do nothing; BUS as a latched port.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mcs48
(
	input             clk,
	input             reset,
	input             ce,

	output     [11:0] rom_addr,
	input       [7:0] rom_data,    // valid well before the next ce

	output      [7:0] x_addr,      // MOVX
	output      [7:0] x_dout,
	input       [7:0] x_din,
	output            x_wr,        // one clk long

	input       [7:0] p1_in,
	input       [7:0] p2_in,
	output reg  [7:0] p1,
	output reg  [7:0] p2,
	input             t0,
	input             t1,
	input             int_n
);

reg [7:0] ram[0:63];
reg [7:0] a, op, tmr;
reg [11:0] pc;
reg       cy, ac, f0, bs, f1, mbf;
reg [2:0] sp;
reg       second;                  // second cycle of an instruction
reg       irq_ack, ie, tie, in_irq, tf, tirq;
reg       t_on, c_on, t1_old;
reg [4:0] pre;

wire [7:0] ins  = second ? op : rom_data;
wire [7:0] arg  = rom_data;
wire [7:0] psw  = {cy, ac, f0, bs, 1'b1, sp};
wire [5:0] rn   = {1'b0, bs, bs, ins[2:0]};
wire [5:0] ri   = {1'b0, bs, bs, 2'b00, ins[0]};
wire [7:0] vr   = ram[rn];
wire [7:0] vp   = ram[ri];
wire [7:0] m    = ram[vp[5:0]];
wire [7:0] src  = ins[3] ? vr : (ins[2:0] == 3'd3) ? arg : m;

wire [11:0] pc1 = {pc[11], pc[10:0] + 11'd1};
wire movp = second && (op == 8'hA3 || op == 8'hB3 || op == 8'hE3);
assign rom_addr = !movp ? pc : (op == 8'hE3) ? {4'h3, a} : {pc[11:8], a};

assign x_addr = vp;
assign x_dout = a;
assign x_wr   = ce & second & (op[7:1] == 7'b1001000);

// two cycles: everything with a second byte, and the port and return instructions
reg two;
always @(*) begin
	two = 0;
	casez (ins)
		8'b????_0100,                             // JMP CALL
		8'b???1_0010, 8'b????_0110,
		8'b0000_0010, 8'b0000_1000, 8'b0000_1001, 8'b0000_1010,
		8'b0011_10??, 8'b0011_11??, 8'b0000_11??,
		8'b1000_1???, 8'b1001_1???, 8'b1000_000?, 8'b1001_000?,
		8'b1000_0011, 8'b1001_0011, 8'b1010_0011, 8'b1011_0011, 8'b1110_0011,
		8'b000?_0011, 8'b0010_0011, 8'b0100_0011, 8'b0101_0011, 8'b1101_0011,
		8'b1011_000?, 8'b1011_1???, 8'b1110_1???: two = 1;
		default: ;
	endcase
end

wire       with_c = (ins[7:4] == 4'h1 || ins[7:4] == 4'h7) & cy;
wire [8:0] sum  = {1'b0, a} + {1'b0, src} + {8'd0, with_c};
wire [4:0] half = {1'b0, a[3:0]} + {1'b0, src[3:0]} + {4'd0, with_c};
wire [7:0] vdec = vr - 8'd1;

// decimal adjust
wire       da1  = ac | (a[3:0] > 4'd9);
wire [8:0] dad  = {1'b0, a} + (da1 ? 9'd6 : 9'd0);
wire       da2  = cy | dad[8] | (dad[7:4] > 4'd9);
wire [7:0] daq  = dad[7:0] + (da2 ? 8'h60 : 8'h00);

reg cond;
always @(*) casez (op)
	8'h16: cond = tf;
	8'h26: cond = ~t0;
	8'h36: cond = t0;
	8'h46: cond = ~t1;
	8'h56: cond = t1;
	8'h76: cond = f1;
	8'h86: cond = ~int_n;
	8'h96: cond = (a != 0);
	8'hB6: cond = f0;
	8'hC6: cond = (a == 0);
	8'hE6: cond = ~cy;
	8'hF6: cond = cy;
	8'b???1_0010: cond = a[op[7:5]];
	8'b1110_1???: cond = (vdec != 0);
	default: cond = 0;
endcase

wire       want_ext = ie & ~int_n;
wire       want_tmr = tie & tirq;
wire       take_irq = ~second & ~in_irq & ~irq_ack & (want_ext | want_tmr);
wire [2:0] sp_1 = sp - 3'd1;
wire [5:0] st_w = 6'd8 + {2'b00, sp, 1'b0};
wire [5:0] st_r = 6'd8 + {2'b00, sp_1, 1'b0};

integer i;
always @(posedge clk) begin
	if (ce) begin
		// ------------------------------------------------ timer
		t1_old <= t1;
		if (t_on) begin
			pre <= pre + 5'd1;
			if (pre == 5'd31) begin tmr <= tmr + 8'd1; if (tmr == 8'hFF) begin tf <= 1; if (tie) tirq <= 1; end end
		end
		if (c_on && t1_old && !t1) begin tmr <= tmr + 8'd1; if (tmr == 8'hFF) begin tf <= 1; if (tie) tirq <= 1; end end

		// ------------------------------------------------ interrupt: a call of two cycles
		if (take_irq) irq_ack <= 1;
		else if (irq_ack) begin
			irq_ack <= 0;
			in_irq <= 1;
			ram[st_w] <= pc[7:0];
			ram[st_w + 6'd1] <= {cy, ac, f0, bs, pc[11:8]};
			sp <= sp + 3'd1;
			pc <= want_ext ? 12'd3 : 12'd7;
			if (!want_ext) tirq <= 0;
		end

		// ------------------------------------------------ first cycle
		else if (!second) begin
			pc <= pc1;
			op <= rom_data;
			second <= two;
			if (!two) casez (ins)
				8'h05: ie <= 1;
				8'h15: ie <= 0;
				8'h25: tie <= 1;
				8'h35: begin tie <= 0; tirq <= 0; end
				8'h07: a <= a - 8'd1;
				8'h17: a <= a + 8'd1;
				8'b0001_000?: ram[vp[5:0]] <= m + 8'd1;
				8'b0001_1???: ram[rn] <= vr + 8'd1;
				8'b1100_1???: ram[rn] <= vdec;
				8'b0010_000?: begin a <= m; ram[vp[5:0]] <= a; end
				8'b0010_1???: begin a <= vr; ram[rn] <= a; end
				8'b0011_000?: begin a[3:0] <= m[3:0]; ram[vp[5:0]] <= {m[7:4], a[3:0]}; end
				8'h27: a <= 0;
				8'h37: a <= ~a;
				8'h47: a <= {a[3:0], a[7:4]};
				8'h57: begin a <= daq; cy <= da2; end
				8'h67: {a, cy} <= {cy, a};
				8'h77: a <= {a[0], a[7:1]};
				8'hE7: a <= {a[6:0], a[7]};
				8'hF7: {cy, a} <= {a, cy};
				8'b0100_000?, 8'b0100_1???: a <= a | src;
				8'b0101_000?, 8'b0101_1???: a <= a & src;
				8'b1101_000?, 8'b1101_1???: a <= a ^ src;
				8'b011?_000?, 8'b011?_1???: begin {cy, a} <= sum; ac <= half[4]; end
				8'h42: a <= tmr;
				8'h62: tmr <= a;
				8'h45: begin c_on <= 1; t_on <= 0; end
				8'h55: begin t_on <= 1; c_on <= 0; pre <= 0; end
				8'h65: begin t_on <= 0; c_on <= 0; end
				8'h85: f0 <= 0;
				8'h95: f0 <= ~f0;
				8'hA5: f1 <= 0;
				8'hB5: f1 <= ~f1;
				8'h97: cy <= 0;
				8'hA7: cy <= ~cy;
				8'b1010_000?: ram[vp[5:0]] <= a;
				8'b1010_1???: ram[rn] <= a;
				8'b1111_000?: a <= m;
				8'b1111_1???: a <= vr;
				8'hC5: bs <= 0;
				8'hD5: bs <= 1;
				8'hC7: a <= psw;
				8'hD7: begin cy <= a[7]; ac <= a[6]; f0 <= a[5]; bs <= a[4]; sp <= a[2:0]; end
				8'hE5: mbf <= 0;
				8'hF5: mbf <= 1;
				default: ;
			endcase
		end

		// ------------------------------------------------ second cycle
		else begin
			second <= 0;
			casez (op)
				8'b???0_0100: pc <= {mbf & ~in_irq, op[7:5], arg};
				8'b???1_0100: begin
					ram[st_w] <= pc1[7:0];
					ram[st_w + 6'd1] <= {cy, ac, f0, bs, pc1[11:8]};
					sp <= sp + 3'd1;
					pc <= {mbf & ~in_irq, op[7:5], arg};
				end
				8'h83, 8'h93: begin
					sp <= sp_1;
					pc <= {ram[st_r + 6'd1][3:0], ram[st_r]};
					if (op[4]) begin {cy, ac, f0, bs} <= ram[st_r + 6'd1][7:4]; in_irq <= 0; end
				end
				8'b???1_0010, 8'b????_0110, 8'b1110_1???: begin
					pc <= cond ? {pc[11:8], arg} : pc1;
					if (op[7:3] == 5'b11101) ram[rn] <= vdec;
					if (op == 8'h16) tf <= 0;
				end
				8'h03, 8'h13: begin {cy, a} <= sum; ac <= half[4]; pc <= pc1; end
				8'h23: begin a <= arg; pc <= pc1; end
				8'h43: begin a <= a | arg; pc <= pc1; end
				8'h53: begin a <= a & arg; pc <= pc1; end
				8'hD3: begin a <= a ^ arg; pc <= pc1; end
				8'b1011_000?: begin ram[vp[5:0]] <= arg; pc <= pc1; end
				8'b1011_1???: begin ram[rn] <= arg; pc <= pc1; end
				8'h09: a <= p1 & p1_in;
				8'h0A: a <= p2 & p2_in;
				8'h39: p1 <= a;
				8'h3A: p2 <= a;
				8'h89: begin p1 <= p1 | arg; pc <= pc1; end
				8'h8A: begin p2 <= p2 | arg; pc <= pc1; end
				8'h99: begin p1 <= p1 & arg; pc <= pc1; end
				8'h9A: begin p2 <= p2 & arg; pc <= pc1; end
				8'h88, 8'h98: pc <= pc1;
				8'b1000_000?: a <= x_din;
				8'hA3, 8'hE3: a <= arg;
				8'hB3: pc <= {pc[11:8], arg};
				default: ;
			endcase
		end
	end

	if (reset) begin
		pc <= 0; second <= 0; sp <= 0; bs <= 0; cy <= 0; ac <= 0; f0 <= 0; f1 <= 0; mbf <= 0; a <= 0; op <= 0;
		ie <= 0; tie <= 0; in_irq <= 0; irq_ack <= 0; tf <= 0; tirq <= 0; t_on <= 0; c_on <= 0; tmr <= 0; pre <= 0; t1_old <= 0;
		p1 <= 8'hFF; p2 <= 8'hFF;
		for (i = 0; i < 64; i = i + 1) ram[i] <= 0;
	end
end

endmodule
