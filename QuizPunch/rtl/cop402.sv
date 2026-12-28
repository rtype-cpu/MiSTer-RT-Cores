//============================================================================
//  National Semiconductor COP402: the COP420 without its program memory
//
//  4 bits, 64 digits of RAM, up to 1 KB of program outside of this module.
//  "ce" is one instruction cycle (CKI divided by 16 here); a byte of the
//  program takes one, also when it is skipped. JID and LQID take two.
//  "half" comes between two "ce": the serial clock SK is low from "ce" to
//  "half" and high from "half" to "ce".
//
//  Not in here: the MICROBUS option.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cop402
(
	input             clk,
	input             ce, half,
	input             reset,

	output      [9:0] rom_a,        // the byte must be there at the next "ce"
	input       [7:0] rom_d,

	input       [7:0] l_in,
	output      [7:0] l_out,
	output            l_oe,
	input       [3:0] in,
	input       [3:0] g_in,
	output reg  [3:0] g,
	output reg  [3:0] d,
	input             si,
	output            so,
	output reg        sk
);

reg [9:0] pc, sa, sb, sc;
reg [3:0] a, en, sio;
reg [1:0] br;
reg [3:0] bd;
reg [7:0] q, op;
reg       c, skl, skip, lbi, second, ind, skt, kept;
reg [9:0] t;
reg [2:0] in3, in1, in0;            // the last levels of these inputs
reg       il3, il1, il0;
reg [3:0] sih;
reg       so_r;                     // the bit that has just left SIO: it stays on SO for one cycle
reg [3:0] ram[0:63];

assign rom_a = pc;
assign l_out = q;
assign l_oe  = en[2];
assign so    = en[3] & (en[0] | so_r);

wire [7:0] i  = second ? op : rom_d;                // the instruction
wire [7:0] y  = rom_d;                              // its last byte
wire       two = i == 8'h23 || i == 8'h33 || (i[7:4] == 4'h6 && !i[2]);
wire       table_op = i == 8'hFF || i == 8'hBF;      // JID, LQID: the second byte comes from the table
wire       jump = (i[7] && i != 8'hBF) || i[7:4] == 4'h6 || i[7:1] == 7'h24;
wire       is_lbi = (i[7:6] == 2'b00 && i[3]) || (i == 8'h33 && y[7:6] == 2'b10);
wire [5:0] ad = (i == 8'h23) ? y[5:0] : {br, bd};
wire [3:0] m  = ram[ad];
wire [9:0] next = pc + 1'd1;
wire       near23 = next[9:7] == 3'b001;            // the address after this byte decides
wire       irq = en[1] & il1 & ~second & ~jump & ~(lbi & is_lbi);
wire [4:0] sum_asc  = {1'b0, a}  + m + c;
wire [4:0] sum_casc = {1'b0, ~a} + m + c;
wire [4:0] sum_aisc = {1'b0, a}  + i[3:0];
wire [3:0] si_new = {sih[2:0], si};

reg       we;
reg [3:0] wd;
always @(*) begin                                   // what goes into the RAM
	we = 0; wd = a;
	if (i[7:6] == 2'b00 && (i[3:0] == 4 || i[3:0] == 6 || i[3:0] == 7)) we = 1;
	else if (i[7:4] == 4'h7) begin we = 1; wd = i[3:0]; end
	else case (i)
		8'h4C: begin we = 1; wd = m & 4'hE; end
		8'h45: begin we = 1; wd = m & 4'hD; end
		8'h42: begin we = 1; wd = m & 4'hB; end
		8'h43: begin we = 1; wd = m & 4'h7; end
		8'h4D: begin we = 1; wd = m | 4'h1; end
		8'h47: begin we = 1; wd = m | 4'h2; end
		8'h46: begin we = 1; wd = m | 4'h4; end
		8'h4B: begin we = 1; wd = m | 4'h8; end
		8'h23: we = y[7];
		8'h33: if (y == 8'h2C) begin we = 1; wd = q[7:4]; end
		       else if (y == 8'h2E) begin we = 1; wd = l_in[7:4]; end
		default: ;
	endcase
end

wire       fetch_only = (two | table_op) & ~second;  // only the first byte so far
wire       run = ce & ~irq & ~fetch_only & ~skip & ~(lbi & is_lbi);
wire [3:0] sio_x = (run && i == 8'h4F) ? a : sio;
always @(posedge clk) if (run & we & ~reset) ram[ad] <= wd;

always @(posedge clk) begin
	if (half && !en[0]) sk <= skl;                   // the clock of the shift register
	if (ce) begin
		pc <= next;
		op <= i;
		second <= 0;
		if (irq) begin
			il1 <= 0; en[1] <= 0; kept <= skip; skip <= 0;
			sc <= sb; sb <= sa; sa <= pc; pc <= 10'h0FF;     // the instruction that was read is read again later
		end
		else if (skip & table_op & ~second) skip <= 0;
		else if (table_op & ~second) begin
			second <= 1;
			if (i == 8'hBF) begin sc <= sb; sb <= sa; sa <= next; end
			pc <= {next[9:8], a, m};
		end
		else if (two & ~second) second <= 1;
		else if (skip) skip <= 0;
		else if (lbi & is_lbi) ;                       // of several LBI in a row only the first counts
		else begin
			lbi <= is_lbi;
			casez (i)
				8'h00: a <= 0;                             // CLRA
				8'h01: skip <= ~m[0];                      // SKMBZ
				8'h11: skip <= ~m[1];
				8'h03: skip <= ~m[2];
				8'h13: skip <= ~m[3];
				8'h02: a <= a ^ m;                         // XOR
				8'b00??0100: begin a <= m; bd <= bd + 1'd1; br <= br ^ i[5:4]; skip <= &bd; end    // XIS
				8'b00??0101: begin a <= m; br <= br ^ i[5:4]; end                                 // LD
				8'b00??0110: begin a <= m; br <= br ^ i[5:4]; end                                 // X
				8'b00??0111: begin a <= m; bd <= bd - 1'd1; br <= br ^ i[5:4]; skip <= bd == 0; end // XDS
				8'b00??1???: {br, bd} <= {i[5:4], i[3:0] + 4'd1};                                 // LBI
				8'h10: begin {c, a} <= sum_casc; skip <= sum_casc[4]; end                         // CASC
				8'h12: begin a <= {2'b00, br}; br <= a[1:0]; end                                  // XABR
				8'h20: skip <= c;                          // SKC
				8'h21: skip <= a == m;                     // SKE
				8'h22: c <= 1;
				8'h32: c <= 0;
				8'h30: begin {c, a} <= sum_asc; skip <= sum_asc[4]; end                           // ASC
				8'h31: a <= a + m;                         // ADD
				8'h40: a <= ~a;                            // COMP
				8'h41: begin skip <= skt; skt <= 0; end    // SKT
				8'h48: begin pc <= sa; sa <= sb; sb <= sc; skip <= kept; end                      // RET
				8'h49: begin pc <= sa; sa <= sb; sb <= sc; skip <= 1; end                         // RETSK
				8'h4A: a <= a + 4'd10;                     // ADT
				8'h4E: a <= bd;                            // CBA
				8'h4F: begin a <= sio; skl <= c; end       // XAS, see below
				8'h50: bd <= a;                            // CAB
				8'h5?: begin a <= sum_aisc[3:0]; skip <= sum_aisc[4]; end                         // AISC
				8'b01100???: pc <= {i[1:0], y};            // JMP
				8'b01101???: begin sc <= sb; sb <= sa; sa <= next; pc <= {i[1:0], y}; end          // JSR
				8'h7?: bd <= bd + 1'd1;                    // STII
				8'h23: a <= m;                             // LDD, XAD
				8'h33: casez (y)
					8'h01: skip <= ~g_in[0];                // SKGBZ
					8'h11: skip <= ~g_in[1];
					8'h03: skip <= ~g_in[2];
					8'h13: skip <= ~g_in[3];
					8'h21: skip <= g_in == 0;               // SKGZ
					8'h28: a <= in;                         // ININ
					8'h29: begin a <= {il3, 2'b00, il0}; il3 <= 0; il0 <= 0; end    // INIL
					8'h2A: a <= g_in;                       // ING
					8'h2C: a <= q[3:0];                     // CQMA
					8'h2E: a <= l_in[3:0];                  // INL
					8'h3A: g <= m;                          // OMG
					8'h3C: q <= {a, m};                     // CAMQ
					8'h3E: d <= bd;                         // OBD
					8'h5?: g <= y[3:0];                     // OGI
					8'h6?: en <= y[3:0];                    // LEI
					8'b10??????: {br, bd} <= y[5:0];        // LBI
					default: ;
				endcase
				8'hFF: pc <= {pc[9:8], y};                 // JID
				8'hBF: begin q <= y; pc <= sa; sa <= sb; sb <= sc; end                            // LQID
				8'b1???????:
					if (near23) pc <= {next[9:7], i[6:0]};   // JP in pages 2 and 3
					else if (i[6]) pc <= {next[9:6], i[5:0]}; // JP
					else begin sc <= sb; sb <= sa; sa <= next; pc <= {4'b0010, i[5:0]}; end        // JSRP
				default: ;
			endcase
		end

		// SIO: shifts at the end of each cycle, or counts falling edges of SI. XAS exchanges it before that
		sih <= si_new;
		if (en[0]) sio <= sio_x - {3'd0, si_new == 4'b1100};
		else       sio <= {sio_x[2:0], si};
		so_r <= sio_x[3];
		sk <= en[0] & ((run && i == 8'h4F) ? c : skl);

		in3 <= {in3[1:0], in[3]}; in1 <= {in1[1:0], in[1]}; in0 <= {in0[1:0], in[0]};
		if ({in3[1:0], in[3]} == 3'b100) il3 <= 1;
		if ({in1[1:0], in[1]} == 3'b100) il1 <= 1;
		if ({in0[1:0], in[0]} == 3'b100) il0 <= 1;

		t <= t + 1'd1;
		if (&t) skt <= 1;
	end
	if (reset) begin
		pc <= 0; a <= 0; br <= 0; bd <= 0; c <= 0; en <= 0; g <= 0; d <= 0; skl <= 1; sk <= 0; t <= 0; skt <= 1; sio <= 0; so_r <= 0;
		skip <= 0; lbi <= 0; second <= 0; kept <= 0; op <= 0; q <= 0; sa <= 0; sb <= 0; sc <= 0;
		in3 <= 0; in1 <= 0; in0 <= 0; il3 <= 0; il1 <= 0; il0 <= 0; sih <= 0;
	end
end
endmodule
