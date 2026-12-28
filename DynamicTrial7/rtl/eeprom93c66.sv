//============================================================================
//  93C66 with 256 words of 16 bits
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module eeprom93c66
(
	input             clk,
	input             ce,             // 6.75 MHz, for the writing times
	input             reset,
	input             cs, sk, di,
	output            dout,

	input             l_wr,           // byte access for loading and saving, low byte first as in MAME's file
	input       [8:0] l_a,
	input       [7:0] l_d,
	output      [7:0] l_q,
	output reg        changed         // one clock: the program has written
);
typedef enum logic [2:0] {OFF, START, CMD, RD, DATA, FIN} st_t;
st_t st = OFF;
reg        cs_o = 0, sk_o = 0, locked = 1, all;
reg  [9:0] acc;
reg  [4:0] n;
reg [16:0] sh;
reg [16:0] busy = 0;
reg  [8:0] fill = 9'h100;             // a new chip is all ones
reg  [7:0] wa;
reg [15:0] wd = 16'hFFFF;
reg        we = 0;
wire       up = sk & ~sk_o;
wire [9:0] c  = {acc[8:0], di};
wire [15:0] rdq, lq, sd = {sh[14:0], di};
assign dout = st == RD ? sh[16] : st == START ? busy == 0 : 1'b1;

wire [1:0] wen = l_wr ? {l_a[0], ~l_a[0]} : {2{we}};
wram2 #(8) mem(.clk(clk), .a_addr(l_wr ? l_a[8:1] : we ? wa : acc[7:0]), .a_din(l_wr ? {2{l_d}} : wd), .a_we(wen), .a_dout(rdq),
	.b_addr(l_a[8:1]), .b_en(~|wen), .b_dout(lq));
assign l_q = l_a[0] ? lq[15:8] : lq[7:0];

always @(posedge clk) begin
	cs_o <= cs; sk_o <= sk; we <= 0; changed <= 0;
	if (busy != 0 && ce) busy <= busy - 1'd1;
	if (fill[8]) begin we <= 1; wa <= fill[7:0]; fill <= fill + 1'd1; end
	if (up) case (st)
		START: if (di && busy == 0) begin st <= CMD; acc <= 0; n <= 0; end
		CMD: begin
			acc <= c; n <= n + 1'd1;
			if (n == 5'd9) begin
				n <= 0; sh <= 0; all <= 0;
				case (c[9:8])
					2'd2: st <= RD;
					2'd1: st <= DATA;
					2'd3: if (locked) st <= OFF; else begin st <= FIN; we <= 1; wa <= c[7:0]; wd <= 16'hFFFF; busy <= 17'd6750; changed <= 1; end
					2'd0: case (c[7:6])
						2'd0: begin locked <= 1; st <= OFF; end
						2'd3: begin locked <= 0; st <= OFF; end
						2'd1: begin st <= DATA; all <= 1; end
						2'd2: if (locked) st <= OFF; else begin st <= FIN; fill <= 9'h100; wd <= 16'hFFFF; busy <= 17'd54000; changed <= 1; end
					endcase
				endcase
			end
		end
		RD: begin
			n <= n == 5'd16 ? 5'd1 : n + 1'd1;           // goes on with the next word
			if (n == 0) begin sh <= {rdq, 1'b1}; acc[7:0] <= acc[7:0] + 1'd1; end
			else if (n == 5'd16) begin sh <= {rdq, 1'b1}; acc[7:0] <= acc[7:0] + 1'd1; end
			else sh <= {sh[15:0], 1'b1};
		end
		DATA: begin
			sh <= {1'b0, sd}; n <= n + 1'd1;
			if (n == 5'd15) begin
				if (locked) st <= OFF;
				else begin st <= FIN; wd <= sd; changed <= 1; busy <= all ? 17'd54000 : 17'd13500; if (all) fill <= 9'h100; else begin we <= 1; wa <= acc[7:0]; end end
			end
		end
		default: ;
	endcase
	if (cs & ~cs_o && st == OFF) st <= START;
	if (~cs & cs_o) st <= OFF;
	if (reset) begin st <= OFF; locked <= 1; busy <= 0; cs_o <= 0; sk_o <= 0; end
end
endmodule
