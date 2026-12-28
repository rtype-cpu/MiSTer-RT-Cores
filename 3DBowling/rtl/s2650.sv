//============================================================================
//  Signetics 2650 processor
//
//  Written from the Signetics manual of 1975. One step (ce) is one processor
//  cycle, three clocks of the chip. Every cycle has at most one transfer, and
//  each instruction takes the number of cycles the manual gives: 2 to 4, and 2
//  more for an indirect address.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module s2650
(
	input             clk,
	input             ce,            // end of a cycle: din is taken, a write is done
	input             reset,

	output     [14:0] addr,
	output      [7:0] dout,
	input       [7:0] din,
	output            rd,            // the cycle reads
	output            wr,            // the cycle writes
	output            io,            // the cycle is a port, not memory
	output            io_ext,        // port with a number, addr[7:0]. Otherwise addr[14] tells data (1) or control (0)
	output            intack,        // the cycle takes the address of the interrupt from din

	input             irq,           // level
	input             halt_n,        // PAUSE: 0 stops before the next instruction
	input             sense,
	output            flag,

	output            first,         // the next step is the start of an instruction
	output            ret_taken      // the step before was the end of a RETC that returned (for the simulation)
);

localparam [3:0] OP = 0, A1 = 1, A2 = 2, I1 = 3, I2 = 4, X = 5, Z = 6, Z2 = 7, HLT = 8, V1 = 9;

reg  [3:0] st;
reg  [7:0] ir, hr;
reg [12:0] iar;
reg  [1:0] page;
reg [14:0] ea;
reg   [6:0] ea_high;                // first byte of an indirect address
reg  [7:0] r[0:6];                  // r0, r1-r3, r1'-r3'
reg [14:0] ras[0:7];
reg  [2:0] sp;
reg        fo, ii;
reg  [1:0] cc;                      // 0 zero, 1 plus, 2 minus
reg        idc, rs, wc, ovf, com, c;

wire [7:0] psl = {cc, idc, rs, wc, ovf, com, c};
wire [7:0] psu = {sense, fo, ii, 2'b00, sp};
assign flag = fo;

function [2:0] ix(input [1:0] n, input b);
	ix = (n == 0) ? 3'd0 : b ? {1'b0, n} + 3'd3 : {1'b0, n};
endfunction
wire [2:0] ri = ix(ir[1:0], rs);
wire [7:0] rn = r[ri];
wire [7:0] r3 = r[ix(2'd3, rs)];

// ---------------------------------------------------------------- kinds of instruction

// ir[7:5] tells the operation, ir[4:2] the form
wire [2:0] f = ir[4:2];
wire f_z = f == 0, f_i = f == 1, f_r = f == 2, f_a = f == 3;      // register, immediate, relative, absolute
wire is_alu    = ~ir[4];
wire is_br     = ir[4] & ir[3];
wire is_abs    = ir[2];
wire [7:0] o = ir;
wire g_ret  = o[7:2] == 6'h05 || o[7:2] == 6'h0D;                  // 14 RETC, 34 RETE
wire g_dar  = o[7:2] == 6'h25;                                     // 94
wire g_rot  = o[7:2] == 6'h14 || o[7:2] == 6'h34;                  // 50 RRR, D0 RRL
wire g_rext = o[7:2] == 6'h15;                                     // 54 REDE
wire g_wext = o[7:2] == 6'h35;                                     // D4 WRTE
wire g_tmi  = o[7:2] == 6'h3D;                                     // F4
wire g_wnex = o[7:2] == 6'h2C || o[7:2] == 6'h3C;                  // B0 WRTC, F0 WRTD
wire is_store = is_alu && ir[7:5] == 3'd6 && ir[3];

wire stopped = ~halt_n;
wire go_int  = irq & ~ii & ~stopped;

// ---------------------------------------------------------------- branches

wire       b_sub  = ir[5] & ~(ir[7:6] == 2'b11);                   // 38, 78, B8 and the absolute ones
wire       b_zero = (ir == 8'h9B || ir == 8'hBB);                  // relative to address 0
wire       b_x    = (ir == 8'h9F || ir == 8'hBF);                  // indexed with register 3
wire [7:0] stepped = ir[5] ? rn - 1'd1 : rn + 1'd1;                // D8 up, F8 down
reg        take;
always @(*) case (ir[7:6])
	2'b00: take = (ir[1:0] == 3) || (cc == ir[1:0]);
	2'b01: take = |rn;
	2'b10: take = (ir[1:0] == 3) || (cc != ir[1:0]);
	2'b11: take = |stepped;
endcase

// ---------------------------------------------------------------- addresses

wire [12:0] iar1 = iar + 1'd1;
wire [12:0] disp = {{6{din[6]}}, din[6:0]};
// index: the register is stepped first, and register 0 holds the data
wire  [7:0] xr   = (hr[6:5] == 2'd1) ? rn + 1'd1 : (hr[6:5] == 2'd2) ? rn - 1'd1 : rn;
function [14:0] indexed(input [14:0] a, input [7:0] x);
	reg [12:0] low;
	begin low = a[12:0] + {5'd0, x}; indexed = {a[14:13], low}; end
endfunction
wire        ax    = is_alu & f_a & |hr[6:5];
wire  [2:0] di    = ax ? 3'd0 : ri;                                // register of the data

assign addr = (st == A1 || st == A2 || st == OP) ? {page, iar}
            : (st == I2) ? {ea[14:13], ea[12:0] + 13'd1}
            : (st == X && !is_alu) ? (io_ext ? {7'd0, ea[7:0]} : {ir[6], 14'd0}) : ea;
assign io_ext = st == X && (g_rext | g_wext);
assign io     = st == X && !is_alu;
assign wr     = st == X && (is_store | g_wext | g_wnex);
assign rd     = (st == OP && !stopped && !go_int) || st == A1 || st == A2 || st == I1 || st == I2 || (st == X && !wr);
assign dout   = is_alu ? r[di] : rn;
assign intack = st == V1;
assign first  = st == OP || st == HLT;

// ---------------------------------------------------------------- arithmetic

reg  [7:0] a, b, q;
reg        qc, qi, qv;
reg  [1:0] qcc;
reg  [8:0] s;
function [1:0] sign(input [7:0] v);
	sign = {v[7], ~v[7] & |v};
endfunction
always @(*) begin
	a = f_z ? r[0] : r[di];
	b = f_z ? rn : din;
	q = b; {qc, qi, qv} = {c, idc, ovf}; s = 0;
	case (ir[7:5])
		3'd1: q = a ^ b;
		3'd2: q = a & b;
		3'd3: q = a | b;
		3'd4: begin
			s = {1'b0, a} + {1'b0, b} + (wc & c); q = s[7:0]; qc = s[8];
			qi = q[4] ^ a[4] ^ b[4]; qv = (a[7] ^ q[7]) & (b[7] ^ q[7]);
		end
		3'd5: begin
			s = {1'b0, a} - {1'b0, b} - (wc & ~c); q = s[7:0]; qc = ~s[8];
			qi = ~(q[4] ^ a[4] ^ b[4]); qv = (a[7] ^ b[7]) & (a[7] ^ q[7]);
		end
		default: ;
	endcase
	qcc = sign(q);
	if (ir[7:5] == 3'd7) qcc = (a == b) ? 2'd0 : (com ? a < b : $signed(a) < $signed(b)) ? 2'd2 : 2'd1;
end

wire [7:0] rot  = ir[7] ? {rn[6:0], wc ? c : rn[7]} : {wc ? c : rn[0], rn[7:1]};
wire [7:0] dadj = {rn[7:4] + (c ? 4'd0 : 4'd10), rn[3:0] + (idc ? 4'd0 : 4'd10)};
wire [7:0] tst  = (ir == 8'hB4) ? psu : (ir == 8'hB5) ? psl : rn;

// ---------------------------------------------------------------- one cycle

reg was_ret;
assign ret_taken = was_ret;

task jump(input [14:0] t, input [12:0] from);
	begin
		{page, iar} <= t;
		if (b_sub) begin sp <= sp + 1'd1; ras[sp + 3'd1] <= {page, from}; end
	end
endtask
task set_psl(input [7:0] v);
	{cc, idc, rs, wc, ovf, com, c} <= v;
endtask

integer i;
always @(posedge clk) begin
	if (ce) begin
		was_ret <= 0;
		case (st)
			OP: if (!stopped) begin
				if (go_int) st <= V1;
				else begin
					ir <= din; iar <= iar1;
					// next cycle, from the code on the bus
					// 10, 11, 90, 91, B6, B7 and C4 to C7 are no instructions: one byte, two cycles, nothing done
					if (!din[4])     st <= (din[3:2] == 0 || din[7:2] == 6'h31) ? Z : A1;
					else if (din[3]) st <= A1;
					else if (din[2]) st <= (din[6] || din[7:1] == 7'h5A) ? A1 : Z;
					else             st <= din[5] ? X : Z;
				end
			end

			A1: begin
				iar <= iar1; hr <= din;
				ea  <= {b_zero ? 2'd0 : page, (b_zero ? 13'd0 : iar1) + disp};
				if (is_alu) begin
					if (f_i) begin
						st <= OP;
						if (ir[7:5] != 3'd7) r[ri] <= q;
						cc <= qcc; {c, idc, ovf} <= {qc, qi, qv};
					end
					else if (f_r) st <= din[7] ? I1 : X;
					else st <= A2;
				end
				else if (is_br) st <= is_abs ? A2 : (din[7] & take) ? I1 : Z;
				else begin ea <= {7'd0, din}; st <= (g_rext | g_wext) ? X : Z; end
			end

			A2: begin
				iar <= iar1;
				if (is_br) begin
					ea <= {hr[6:0], din};
					if (take) begin
						if (hr[7]) st <= I1;
						else begin jump({hr[6:0], din} + (b_x ? {7'd0, r3} : 15'd0), iar1); st <= OP; end
					end
					else st <= OP;
					if (ir[7:6] == 2'b11) r[ri] <= stepped;
				end
				else begin
					ea <= {page, hr[4:0], din};
					if (!hr[7] && ax) ea <= indexed({page, hr[4:0], din}, xr);
					if (!hr[7] && ax) r[ri] <= xr;
					st <= hr[7] ? I1 : X;
				end
			end

			I1: begin ea_high <= din[6:0]; st <= I2; end
			I2: begin
				if (is_br & is_abs) begin jump({ea_high, din} + (b_x ? {7'd0, r3} : 15'd0), iar); st <= OP; end
				else if (is_br) begin ea <= {ea_high, din}; st <= Z; end
				else begin
					ea <= ax ? indexed({ea_high, din}, xr) : {ea_high, din};
					if (ax) r[ri] <= xr;
					st <= X;
				end
			end

			X: begin
				st <= OP;
				if (is_alu) begin
					if (!is_store) begin
						if (ir[7:5] != 3'd7) r[di] <= q;
						cc <= qcc; {c, idc, ovf} <= {qc, qi, qv};
					end
				end
				else if (!wr) begin r[ri] <= din; cc <= sign(din); end
			end

			Z: begin
				st <= OP;
				if (is_alu) begin
					if (ir == 8'h40) st <= HLT;
					else if (ir == 8'hC0 || f_i) ;
					else if (ir[7:5] == 3'd6) begin r[ri] <= r[0]; cc <= sign(r[0]); end
					else begin
						if (ir[7:5] != 3'd7) r[0] <= q;
						cc <= qcc; {c, idc, ovf} <= {qc, qi, qv};
					end
				end
				else if (is_br) begin                                      // relative
					if (take) jump(ea, iar);
					if (ir[7:6] == 2'b11) r[ri] <= stepped;
				end
				else if (g_ret | g_dar) st <= Z2;
				else if (g_rot) begin
					r[ri] <= rot; cc <= sign(rot); ovf <= rot[7] ^ rn[7];
					if (wc) begin c <= ir[7] ? rn[7] : rn[0]; idc <= rot[5]; end
				end
				else if (g_tmi || ir == 8'hB4 || ir == 8'hB5) cc <= ((tst & hr) == hr) ? 2'd0 : 2'd2;
				else case (ir)
					8'h12: begin r[0] <= psu; cc <= sign(psu); end
					8'h13: begin r[0] <= psl; cc <= sign(psl); end
					8'h92: {fo, ii, sp} <= {r[0][6:5], r[0][2:0]};
					8'h93: set_psl(r[0]);
					8'h74: {fo, ii, sp} <= {fo, ii, sp} & ~{hr[6:5], hr[2:0]};
					8'h75: set_psl(psl & ~hr);
					8'h76: {fo, ii, sp} <= {fo, ii, sp} | {hr[6:5], hr[2:0]};
					8'h77: set_psl(psl | hr);
					default: ;
				endcase
			end

			Z2: begin
				st <= OP;
				if (g_dar) r[ri] <= dadj;
				else if (ir[1:0] == 3 || cc == ir[1:0]) begin
					{page, iar} <= ras[sp]; sp <= sp - 1'd1;
					if (ir[5]) ii <= 0; else was_ret <= 1;
				end
			end

			HLT: if (irq & ~ii) st <= V1;

			// interrupt: a jump to a subroutine in the first page, at the address the device gives
			V1: begin
				ea <= {2'd0, disp}; ir <= 8'hBB; ii <= 1;
				st <= din[7] ? I1 : Z;
			end
			default: st <= OP;
		endcase
	end
	if (reset) begin
		st <= OP; ir <= 0; hr <= 0; iar <= 0; page <= 0; ea <= 0; sp <= 0; fo <= 0; ii <= 0; was_ret <= 0;
		cc <= 0; {idc, rs, wc, ovf, com, c} <= 6'b001010;
		for (i = 0; i < 7; i = i + 1) r[i] <= 0;
	end
end
endmodule
