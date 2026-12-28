//============================================================================
//  Hitachi HMCS44C (HD44801) 4-bit microcontroller
//
//  Behaviour follows the HMCS40 data book and MAME's hmcs40 (BSD-3-Clause, hap).
//  One instruction for each cen. P takes two.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module hmcs40
(
	input             clk,
	input             cen,          // one machine cycle
	input             rst,

	output reg [11:0] rom_addr,
	input       [9:0] rom_data,     // must be valid before the next cen

	input             int0,
	input             int1,
	input       [3:0] r0_in,
	input       [3:0] r1_in,
	output     [15:0] d_out,
	output      [3:0] r0_out,
	output      [3:0] r1_out,
	output      [3:0] r2_out,
	output      [3:0] r3_out
);

reg [10:0] pc;
reg [10:0] stack[0:3];
reg  [4:0] upper;
reg        lpu, block, cy2;
reg  [3:0] a, b, x, y, spx, spy;
reg        s, c;
reg  [3:0] tc;
reg  [5:0] pre;
reg        cf, ie, iri, irt, if0, if1, tf, i0l, i1l;
reg [15:0] d;
reg  [3:0] r[0:7];
reg  [2:0] page;                // page of a running P instruction

assign d_out  = d;
assign r0_out = r[0];
assign r1_out = r[1];
assign r2_out = r[2];
assign r3_out = r[3];

wire [9:0] op  = rom_data;
wire [3:0] imm = {op[0], op[1], op[2], op[3]};

// the low six bits of the program counter are a shift register
function [5:0] step(input [5:0] l);
	step = {l[4:0], (l == 6'h1F) ? 1'b1 : (l == 6'h3F) ? 1'b0 : (l[4] == l[5])};
endfunction
wire [10:0] pc_inc = {pc[10:6], step(pc[5:0])};

// 160 x 4 RAM
reg  [3:0] ram[0:255];
wire       is_xamr = (op[9:4] == 6'h0F);
wire [7:0] ea      = is_xamr ? {4'hF, op[3:0]} : {x, y};
wire [7:0] ra      = !ea[7] ? ea : {1'b1, ea[6], 2'b00, ea[3:0]};
wire [3:0] m       = ram[ra];
reg        ram_we;
reg  [3:0] ram_d;

wire take_int = ie & (iri | irt) & ~block;

always @(*) begin
	ram_we = 0;
	ram_d  = a;
	casez (op)
		10'h01?:                            begin ram_we = 1; ram_d = imm; end
		10'h0F?, 10'h208, 10'h209, 10'h20A, 10'h20B,
		10'h110, 10'h111, 10'h114, 10'h115: ram_we = 1;
		10'h220, 10'h221, 10'h222, 10'h223: begin ram_we = 1; ram_d = b; end
		10'h004, 10'h005, 10'h006, 10'h007: begin ram_we = 1; ram_d = m |  (4'd1 << op[1:0]); end
		10'h204, 10'h205, 10'h206, 10'h207: begin ram_we = 1; ram_d = m & ~(4'd1 << op[1:0]); end
		default:;
	endcase
	if (cy2 | take_int) ram_we = 0;
end
always @(posedge clk) if (cen & ~rst & ram_we) ram[ra] <= ram_d;

wire [4:0] amc  = {1'b0, a} + {1'b0, m} + {4'd0, c};
wire [4:0] smc  = {1'b0, m} - {1'b0, a} - {4'd0, ~c};
wire [4:0] am   = {1'b0, a} + {1'b0, m};
wire [4:0] ai   = {1'b0, a} + {1'b0, imm};
wire [4:0] ayy  = {1'b0, y} + {1'b0, a};
wire [4:0] syy  = {1'b0, y} - {1'b0, a};
wire [3:0] y_i  = y + 4'd1;
wire [3:0] y_d  = y - 4'd1;

wire [3:0] r_rd = (op[2:0] == 0) ? (r0_in & r[0]) : (op[2:0] == 1) ? (r1_in & r[1]) : r[op[2:0]];
wire       cal  = (op[9:6] == 4'hF);
wire       br   = (op[9:6] == 4'h7);
wire [10:0] tbl_pc = {pc_inc[10:6], 6'd0} | {op[1:0], c, b, a};

task xsp;
	if (op[0]) begin x <= spx; spx <= x; end
	if (op[1]) begin y <= spy; spy <= y; end
endtask

reg [10:0] npc;
integer i;

always @(posedge clk) begin
	i0l <= int0;
	i1l <= int1;
	if (rst) begin
		pc <= '1; npc = '1;
		{lpu, block, cy2} <= 0;
		{a, b, x, y, spx, spy} <= 0;
		s <= 1; c <= 0; upper <= 0;
		tc <= 0; pre <= 0;
		{cf, ie, iri, irt} <= 0;
		{if0, if1, tf} <= '1;
		d <= '1;
		for (i = 0; i < 8; i = i + 1) r[i] <= '1;
		for (i = 0; i < 4; i = i + 1) stack[i] <= 0;
		rom_addr <= 12'h7FF;
	end
	else begin
		if (cen) begin
			pre <= pre + 1'd1;
			if (&pre & ~cf) begin
				tc <= tc + 1'd1;
				if (&tc & ~tf) begin irt <= 1; tf <= 1; end
			end

			npc = pc;
			block <= 0;
			if (cy2) begin
				// second cycle of P: the pattern goes to A and B, or to R2 and R3
				cy2 <= 0;
				block <= 0;
				if (op[8]) begin a <= {op[0], op[1], op[2], op[3]}; b <= op[7:4]; end
				if (op[9]) begin
					r[2] <= {op[4], op[5], op[6], op[7]};
					r[3] <= {op[0], op[1], op[2], op[3]};
				end
				if (lpu) begin npc = {upper, pc[5:0]}; lpu <= 0; end
			end
			else if (take_int) begin
				stack[0] <= pc; stack[1] <= stack[0]; stack[2] <= stack[1]; stack[3] <= stack[2];
				ie <= 0;
				npc = {4'd0, iri, 6'h3F};
				if (iri) iri <= 0; else irt <= 0;
			end
			else begin
				npc = pc_inc;
				lpu <= 0;
				casez (op)
					10'b0111??????: if (s) npc[5:0] = op[5:0]; else s <= 1;                    // BR
					10'b1111??????: if (s) begin                                               // CAL
							block <= 1;
							stack[0] <= pc_inc; stack[1] <= stack[0]; stack[2] <= stack[1]; stack[3] <= stack[2];
							npc = {5'd0, op[5:0]};
						end else s <= 1;
					10'b11010?????: if (s) begin block <= 1; upper <= op[4:0]; lpu <= 1; end   // LPU

					10'h01?: begin y <= y_i; s <= |y_i; end                                     // LMIIY
					10'h07?: a <= imm;                                                          // LAI
					10'h08?: {s, a} <= ai;                                                      // AI
					10'h0F?: a <= m;                                                            // XAMR
					10'h14?: x <= imm;                                                          // LXI
					10'h15?: y <= imm;                                                          // LYI
					10'h16?: b <= imm;                                                          // LBI
					10'h17?: begin tc <= imm; pre <= 0; end                                     // LTI
					10'h21?: s <= (imm != m);                                                   // MNEI
					10'h27?: s <= (a <= imm);                                                   // ALEI
					10'h28?: s <= (y != imm);                                                   // YNEI

					10'b0011000???: a <= r_rd;                                                  // LAR
					10'b0011100???: b <= r_rd;                                                  // LBR
					10'b1011000???: r[op[2:0]] <= a;                                            // LRA
					10'b1011100???: r[op[2:0]] <= b;                                            // LRB
					10'b1101100???: npc = tbl_pc;                                               // TBR
					10'b1101101???: begin cy2 <= 1; page <= op[2:0]; lpu <= lpu; end            // P

					10'b00000000??: xsp;                                                        // XSP
					10'b00000001??: ;                                                           // SEM
					10'b00000010??: begin a <= m; xsp; end                                      // LAM
					10'b00001000??: begin b <= m; xsp; end                                      // LBM
					10'b00110100??: d[{2'b00, op[1:0]}] <= 1;                                   // SEDD
					10'b10000000??: s <= m[op[1:0]];                                           // TM
					10'b10000001??: ;                                                           // REM
					10'b10000010??: begin a <= m; xsp; end                                      // XMA
					10'b10001000??: begin b <= m; xsp; end                                      // XMB
					10'b10110100??: d[{2'b00, op[1:0]}] <= 0;                                   // REDD

					10'h024: s <= (b <= m);                                                     // BLEM
					10'h030: begin {c, a} <= amc; s <= amc[4]; end                              // AMC
					10'h034: {s, a} <= am;                                                      // AM
					10'h03C: begin tc <= a; pre <= 0; end                                       // LTA
					10'h040: x <= a;                                                            // LXA
					10'h045: if (!c || a > 9) begin a <= a + 4'd10; c <= 0; end                 // DAS
					10'h046: if ( c || a > 9) begin a <= a + 4'd6;  c <= 1; end                 // DAA
					10'h04C: c <= 0;                                                            // REC
					10'h04F: c <= 1;                                                            // SEC
					10'h050: y <= a;                                                            // LYA
					10'h054: begin y <= y_i; s <= |y_i; end                                     // IY
					10'h058: {s, y} <= ayy;                                                     // AYY
					10'h060: b <= a;                                                            // LBA
					10'h064: begin b <= b + 1'd1; s <= (b != 4'hF); end                         // IB
					10'h090: d[y] <= 1;                                                         // SED
					10'h094: s <= d[y];                                                         // TD
					10'h0A0: if1 <= 1;                                                          // SEIF1
					10'h0A1: cf  <= 1;                                                          // SECF
					10'h0A2: if0 <= 1;                                                          // SEIF0
					10'h0A4: ie  <= 1;                                                          // SEIE
					10'h0A5: tf  <= 1;                                                          // SETF

					10'h110, 10'h111: begin                                                     // LMAIY
							y <= y_i; s <= |y_i;
							if (op[0]) begin x <= spx; spx <= x; end
						end
					10'h114, 10'h115: begin                                                     // LMADY
							y <= y_d; s <= ~&y_d;
							if (op[0]) begin x <= spx; spx <= x; end
						end
					10'h118: a <= y;                                                            // LAY
					10'h120: a <= a | b;                                                        // OR
					10'h124: s <= (a != m);                                                     // ANEM
					10'h1A0: s <= if1;                                                          // TIF1
					10'h1A1: s <= i1l;                                                          // TI1
					10'h1A2: s <= if0;                                                          // TIF0
					10'h1A3: s <= i0l;                                                          // TI0
					10'h1A5: s <= tf;                                                           // TTF

					10'h224: begin a <= {c, a[3:1]}; c <= a[0]; end                             // ROTR
					10'h225: begin a <= {a[2:0], c}; c <= a[3]; end                             // ROTL
					10'h230: begin a <= smc[3:0]; c <= ~smc[4]; s <= ~smc[4]; end               // SMC
					10'h234: s <= (a <= m);                                                     // ALEM
					10'h23C: a <= tc;                                                           // LAT
					10'h240: a <= spx;                                                          // LASPX
					10'h244: a <= -a;                                                           // NEGA
					10'h24F: s <= c;                                                            // TC
					10'h250: a <= spy;                                                          // LASPY
					10'h254: begin y <= y_d; s <= ~&y_d; end                                    // DY
					10'h258: begin y <= syy[3:0]; s <= ~syy[4]; end                             // SYY
					10'h260: a <= b;                                                            // LAB
					10'h267: begin b <= b - 1'd1; s <= (b != 0); end                            // DB
					10'h290: d[y] <= 0;                                                         // RED
					10'h2A0: if1 <= 0;                                                          // REIF1
					10'h2A1: cf  <= 0;                                                          // RECF
					10'h2A2: if0 <= 0;                                                          // REIF0
					10'h2A4: ie  <= 0;                                                          // REIE
					10'h2A5: tf  <= 0;                                                          // RETF

					10'h320: b <= ~b;                                                           // COMB
					10'h324: s <= (b != m);                                                     // BNEM
					10'h3A4, 10'h3A7: begin                                                     // RTNI, RTN
							if (!op[1]) ie <= 1;
							npc = stack[0];
							stack[0] <= stack[1]; stack[1] <= stack[2]; stack[2] <= stack[3];
						end
					default:;
				endcase
				// the page set by LPU counts from the instruction after the next
				if (lpu && op[9:3] != 7'b1101101) npc = {upper, npc[5:0]};
			end
			pc <= npc;
			rom_addr <= {1'b0, npc};
			if (!cy2 && !take_int && op[9:3] == 7'b1101101)
				rom_addr <= {1'b0, npc[10:6], 6'd0} | {op[2:0], c, b, a};
		end

		// interrupt requests, on the rising edge
		if (int0 & ~i0l & ~if0) begin iri <= 1; if0 <= 1; end
		if (int1 & ~i1l) begin
			if (!if1) begin iri <= 1; if1 <= 1; end
			if (cf) begin
				tc <= tc + 1'd1;
				if (&tc & ~tf) begin irt <= 1; tf <= 1; end
			end
		end
	end
end

endmodule
