//============================================================================
//  Intel 8035 (8048 without ROM)
//
//  One step per machine cycle (cen, 15 clocks of the crystal). An instruction
//  of two cycles does its work in the second one. 64 bytes of RAM, timer and
//  counter, both interrupts. Program memory is a separate input.
//  Not there: the commands for the 8243 expander (they only take their time),
//  ENT0 CLK and single step, which this board does not use.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module i8035
(
	input             clk,
	input             cen,          // start of a machine cycle, at least 12 clocks apart
	input             hold,         // stand still, also within a machine cycle
	input             reset_n,

	output     [11:0] rom_a,
	input       [7:0] rom_q,        // one clock later

	input             int_n,
	input             t0,
	input             t1,
	input       [7:0] bus_in,
	output reg  [7:0] bus_out,
	input       [7:0] p1_in,
	output reg  [7:0] p1_out,
	input       [7:0] p2_in,
	output reg  [7:0] p2_out,
	output reg  [7:0] xa,           // MOVX address
	output reg        xwr           // MOVX write, one clock
);

reg  [7:0] ram[0:63];
reg [11:0] pc;
reg  [7:0] a, op, rv, mv, timer;
reg        cy, ac, f0, bs, f1, mb;
reg  [2:0] sp;
reg        irq_on, tirq_on, in_irq, tover, tflag;
reg  [1:0] tmode;                   // 1 timer, 2 counter
reg  [4:0] pre;
reg        t1_old;
reg        second;                  // second cycle of the instruction
reg        irq_seq, irq_t;
reg  [3:0] st;                      // clocks after cen, 15 is waiting
reg        look;                    // MOVP, MOVP3, JMPP read the ROM once more

wire [7:0] psw = {cy, ac, f0, bs, 1'b1, sp};
wire       ind = ~op[3];            // @Rr
wire [3:0] hi  = op[7:4], lo = op[3:0];

// two machine cycles
reg two;
always @* casez (op)
	8'b???_0_0100, 8'b???_1_0100: two = 1;                                                    // JMP, CALL
	8'b???10010: two = 1;                                                                     // JBb
	8'h02, 8'h08, 8'h09, 8'h0A, 8'h39, 8'h3A, 8'b0000_11??, 8'b0011_11??: two = 1;
	8'h03, 8'h13, 8'h23, 8'h43, 8'h53, 8'hD3, 8'h83, 8'h93, 8'hA3, 8'hB3, 8'hE3: two = 1;
	8'h16, 8'h26, 8'h36, 8'h46, 8'h56, 8'h76, 8'h86, 8'h96, 8'hB6, 8'hC6, 8'hE6, 8'hF6: two = 1;
	8'b100?_000?, 8'b100?_1???, 8'b1011_000?, 8'b1011_1???, 8'b1110_1???: two = 1;
	default: two = 0;
endcase

reg taken;
always @* case (op)
	8'h16: taken = tflag;  8'h26: taken = ~t0;  8'h36: taken = t0;  8'h46: taken = ~t1;
	8'h56: taken = t1;     8'h76: taken = f1;   8'h86: taken = ~int_n;
	8'h96: taken = |a;     8'hB6: taken = f0;   8'hC6: taken = ~|a; 8'hE6: taken = ~cy;
	8'hF6: taken = cy;
	default: taken = a[op[7:5]];                                                              // JBb
endcase

assign rom_a = !look ? pc : (op == 8'hE3) ? {4'h3, a} : {pc[11:8], a};

wire [11:0] pc_next = {pc[11], pc[10:0] + 11'd1};
wire  [7:0] arg     = rom_q;
wire  [7:0] opnd    = (lo == 4'h3) ? arg : mv;                                               // immediate, @Rr or Rr
wire        cin     = op[4] & cy;                                                            // ADDC has bit 4
wire  [8:0] sum     = {1'b0, a} + {1'b0, opnd} + {8'd0, cin};
wire  [4:0] sum4    = {1'b0, a[3:0]} + {1'b0, opnd[3:0]} + {4'd0, cin};
wire        a11     = mb & ~in_irq;
wire  [2:0] sp_dec  = sp - 3'd1;
wire  [7:0] stk_lo  = ram[{2'b00, 1'b1, 3'd0} + {2'd0, sp_dec, 1'b0}];
wire  [7:0] stk_hi  = ram[{2'b00, 1'b1, 3'd0} + {2'd0, sp_dec, 1'b1}];
wire  [5:0] ra      = {1'b0, bs, bs, op[2:0]};
wire  [5:0] ri      = {1'b0, bs, bs, 2'b00, op[0]};
wire  [5:0] ma      = ind ? rv[5:0] : ra;
wire  [7:0] dec     = mv - 8'd1;
wire        da_l    = ac | (a[3:0] > 4'd9);
wire  [8:0] da_1    = {1'b0, a} + (da_l ? 9'd6 : 9'd0);
wire        da_h    = cy | da_1[8] | (da_1[7:4] > 4'd9);

task call(input [11:0] to);
	begin
		ram[{2'b00, 1'b1, 3'd0} + {2'd0, sp, 1'b0}] <= pc_ret[7:0];
		ram[{2'b00, 1'b1, 3'd0} + {2'd0, sp, 1'b1}] <= {cy, ac, f0, bs, pc_ret[11:8]};
		sp <= sp + 1'd1;
		pc <= to;
	end
endtask
wire [11:0] pc_ret = irq_seq ? pc : pc_next;

wire do_work = (st == 4'd5) && (irq_seq ? second : (second == two));

always @(posedge clk) if (~hold) begin
	xwr <= 0;
	if (st != 4'd15) st <= st + 1'd1;

	if (cen) begin
		st <= 0;
		look <= 0;
		// timer
		if (tmode == 2'd1) begin
			pre <= pre + 1'd1;
			if (&pre) begin
				timer <= timer + 1'd1;
				if (&timer) begin tflag <= 1; if (tirq_on) tover <= 1; end
			end
		end
		if (tmode == 2'd2) begin
			t1_old <= t1;
			if (t1_old & ~t1) begin
				timer <= timer + 1'd1;
				if (&timer) begin tflag <= 1; if (tirq_on) tover <= 1; end
			end
		end
	end

	// first cycle: interrupt or opcode
	if (!second) case (st)
		4'd0: if (!in_irq && ((irq_on & ~int_n) | (tover & tirq_on))) begin
			irq_seq <= 1; irq_t <= ~(irq_on & ~int_n);
		end
		4'd2: if (!irq_seq) begin op <= rom_q; pc <= pc_next; end
		default: ;
	endcase
	if (st == 4'd3) rv <= ram[ri];
	if (st == 4'd4) mv <= ram[ma];
	if (st == 4'd6) begin
		if (irq_seq ? !second : (two & !second)) second <= 1;
		else begin second <= 0; irq_seq <= 0; end
	end

	if (do_work) begin
		if (irq_seq) begin
			in_irq <= 1;
			call(irq_t ? 12'h007 : 12'h003);
			if (irq_t) tover <= 0;
		end
		else casez (op)
			// ---------------------------------------- jumps and calls
			8'b???00100: pc <= {a11, op[7:5], arg};
			8'b???10100: call({a11, op[7:5], arg});
			8'h83: begin pc <= {stk_hi[3] & ~in_irq, stk_hi[2:0], stk_lo}; sp <= sp_dec; end
			8'h93: begin
				pc <= {stk_hi[3:0], stk_lo}; sp <= sp_dec;
				{cy, ac, f0, bs} <= stk_hi[7:4]; in_irq <= 0;
			end
			8'b???10010, 8'h16, 8'h26, 8'h36, 8'h46, 8'h56, 8'h76, 8'h86, 8'h96, 8'hB6, 8'hC6, 8'hE6, 8'hF6: begin
				pc <= taken ? {pc[11:8], arg} : pc_next;
				if (op == 8'h16) tflag <= 0;
			end
			8'b11101???: begin ram[ma] <= dec; pc <= (dec != 0) ? {pc[11:8], arg} : pc_next; end
			8'hA3, 8'hB3, 8'hE3: look <= 1;
			// ---------------------------------------- immediate, Rr, @Rr
			8'h03, 8'h13, 8'b011?_000?, 8'b011?_1???: begin
				a <= sum[7:0]; cy <= sum[8]; ac <= sum4[4]; if (lo == 4'h3) pc <= pc_next;
			end
			8'h43, 8'b0100_000?, 8'b0100_1???: begin a <= a | opnd; if (lo == 4'h3) pc <= pc_next; end
			8'h53, 8'b0101_000?, 8'b0101_1???: begin a <= a & opnd; if (lo == 4'h3) pc <= pc_next; end
			8'hD3, 8'b1101_000?, 8'b1101_1???: begin a <= a ^ opnd; if (lo == 4'h3) pc <= pc_next; end
			8'h23, 8'b1111_000?, 8'b1111_1???: begin a <= opnd; if (lo == 4'h3) pc <= pc_next; end
			8'b0001_000?, 8'b0001_1???: ram[ma] <= mv + 8'd1;
			8'b1100_1???: ram[ma] <= dec;
			8'b0010_000?, 8'b0010_1???: begin a <= mv; ram[ma] <= a; end
			8'b0011_000?: begin a[3:0] <= mv[3:0]; ram[ma] <= {mv[7:4], a[3:0]}; end
			8'b1010_000?, 8'b1010_1???: ram[ma] <= a;
			8'b1011_000?, 8'b1011_1???: begin ram[ma] <= arg; pc <= pc_next; end
			8'b1000_000?: begin xa <= rv; a <= bus_in; end
			8'b1001_000?: begin xa <= rv; bus_out <= a; xwr <= 1; end
			// ---------------------------------------- accumulator and flags
			8'h07: a <= a - 8'd1;
			8'h17: a <= a + 8'd1;
			8'h27: a <= 0;
			8'h37: a <= ~a;
			8'h47: a <= {a[3:0], a[7:4]};
			8'h57: begin a <= da_1[7:0] + (da_h ? 8'h60 : 8'h00); if (da_h) cy <= 1; end
			8'h67: {a, cy} <= {cy, a};
			8'h77: a <= {a[0], a[7:1]};
			8'hE7: a <= {a[6:0], a[7]};
			8'hF7: {cy, a} <= {a, cy};
			8'h97: cy <= 0;
			8'hA7: cy <= ~cy;
			8'h85: f0 <= 0;
			8'h95: f0 <= ~f0;
			8'hA5: f1 <= 0;
			8'hB5: f1 <= ~f1;
			8'hC5: bs <= 0;
			8'hD5: bs <= 1;
			8'hE5: mb <= 0;
			8'hF5: mb <= 1;
			8'hC7: a <= psw;
			8'hD7: {cy, ac, f0, bs, sp} <= {a[7:4], a[2:0]};
			// ---------------------------------------- timer and interrupts
			8'h42: a <= timer;
			8'h62: timer <= a;
			8'h45: begin if (tmode != 2'd2) t1_old <= t1; tmode <= 2'd2; end
			8'h55: begin tmode <= 2'd1; pre <= 0; end
			8'h65: tmode <= 0;
			8'h05: irq_on <= 1;
			8'h15: irq_on <= 0;
			8'h25: tirq_on <= 1;
			8'h35: begin tirq_on <= 0; tover <= 0; end
			// ---------------------------------------- ports
			8'h08: a <= bus_in;
			8'h09: a <= p1_in & p1_out;
			8'h0A: a <= p2_in & p2_out;
			8'h02: bus_out <= a;
			8'h39: p1_out <= a;
			8'h3A: p2_out <= a;
			8'h88: begin bus_out <= bus_out | arg; pc <= pc_next; end
			8'h89: begin p1_out  <= p1_out  | arg; pc <= pc_next; end
			8'h8A: begin p2_out  <= p2_out  | arg; pc <= pc_next; end
			8'h98: begin bus_out <= bus_out & arg; pc <= pc_next; end
			8'h99: begin p1_out  <= p1_out  & arg; pc <= pc_next; end
			8'h9A: begin p2_out  <= p2_out  & arg; pc <= pc_next; end
			default: ;
		endcase
	end
	if (look && st == 4'd8) begin
		if (op == 8'hB3) pc <= {pc[11:8], rom_q}; else a <= rom_q;
		look <= 0;
	end

	if (!reset_n) begin
		pc <= 0; a <= 0; op <= 0; {cy, ac, f0, bs, f1, mb} <= 0; sp <= 0;
		{irq_on, tirq_on, in_irq, tover, tflag} <= 0; tmode <= 0; pre <= 0; timer <= 0; t1_old <= 0;
		second <= 0; irq_seq <= 0; irq_t <= 0; st <= 4'd15; look <= 0;
		bus_out <= 8'hFF; p1_out <= 8'hFF; p2_out <= 8'hFF; xa <= 0;
	end
end

endmodule
