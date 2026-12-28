//============================================================================
//  MC6802 / MC6800 processor
//
//  Every instruction takes the number of cycles of the data sheet. The last
//  cycles of an instruction use the bus as the real part does; idle cycles in
//  the middle put FFFF on the address bus. The 128 bytes of RAM are outside.
//
//  cen is one pulse per E cycle. addr, dout and we belong to the cycle that
//  ends with the next cen, where din is taken.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cpu6802
(
	input             clk,
	input             cen,
	input             rst,
	input             irq,        // active high
	input             nmi,        // rising edge
	input       [7:0] din,
	output reg [15:0] addr,
	output reg  [7:0] dout,
	output reg        we,
	output            sync,       // first cycle of an instruction
	output     [15:0] pc_o
);

localparam [3:0] FETCH = 0, OP1 = 1, OP2 = 2, PAD = 3, RD = 4, RD2 = 5, WR = 6, WR2 = 7,
                 PUSH = 8, PULL = 9, VEC1 = 10, VEC2 = 11, WAIT = 12;

reg [3:0]  st, after;             // after: state that follows the idle cycles
reg [1:0]  pads;
reg [7:0]  ir, a, b, tmp;
reg [15:0] pc, x, sp, ea;
reg        h, i, n, z, v, c;
reg [2:0]  cnt;                   // byte of the stack frame
reg        frame;                 // whole stack frame, not just a return address
reg [1:0]  vec;                   // FFF8 irq, FFFA swi, FFFC nmi, FFFE reset
reg        nmi_old, nmi_pend, waiting, late;

assign sync = st == FETCH;
assign pc_o = pc;

wire [7:0] cc = {2'b11, h, i, n, z, v, c};

// ---------------------------------------------------------------- decoding
wire       is_store = ir[7] && (ir[3:0] == 4'h7 || ir[3:0] == 4'hF);
wire       wide     = ir[7] && (ir[3:0] == 4'hC || ir[3:0] == 4'hE || ir[3:0] == 4'hF);
wire       is_jsr   = ir == 8'hAD || ir == 8'hBD;
wire       is_bsr   = ir == 8'h8D;
wire       is_jmp   = ir == 8'h6E || ir == 8'h7E;
wire       is_rmw   = ir[7:6] == 2'b01;            // 40-7F
wire       acc_b    = ir[7] ? ir[6] : ir[4];       // for 40-5F and 80-FF
wire [7:0] acc      = acc_b ? b : a;
wire       no_write = ir[3:0] == 4'hD;             // TST

// -------------------------------------------- one operand: 40-7F
reg  [7:0] u_r; reg u_c, u_v;
wire [7:0] u_in = (ir[7:5] == 3'b010) ? acc : din;
always @* begin
	u_r = u_in; u_c = c; u_v = 0;
	case (ir[3:0])
		4'h0: begin u_r = -u_in; u_c = u_in != 0; u_v = u_in == 8'h80; end
		4'h3: begin u_r = ~u_in; u_c = 1; end
		4'h4: begin u_r = {1'b0, u_in[7:1]}; u_c = u_in[0]; u_v = u_in[0]; end
		4'h6: begin u_r = {c, u_in[7:1]}; u_c = u_in[0]; u_v = c ^ u_in[0]; end
		4'h7: begin u_r = {u_in[7], u_in[7:1]}; u_c = u_in[0]; u_v = u_in[7] ^ u_in[0]; end
		4'h8: begin u_r = {u_in[6:0], 1'b0}; u_c = u_in[7]; u_v = u_in[7] ^ u_in[6]; end
		4'h9: begin u_r = {u_in[6:0], c}; u_c = u_in[7]; u_v = u_in[7] ^ u_in[6]; end
		4'hA: begin u_r = u_in - 8'd1; u_v = u_in == 8'h80; end
		4'hC: begin u_r = u_in + 8'd1; u_v = u_in == 8'h7F; end
		4'hD: u_c = 0;
		4'hF: begin u_r = 0; u_c = 0; end
		default: ;
	endcase
end

// -------------------------------------------- two operands: 80-FF, and SBA CBA ABA
reg  [8:0] d_s; reg d_h, d_v, d_c;
reg  [7:0] d_r;
wire       inh  = ir[7:5] == 3'b000;               // SBA 10, CBA 11, ABA 1B
wire [7:0] d_a  = inh ? a : acc;
wire [7:0] d_b  = inh ? b : din;
wire [3:0] d_op = inh ? (ir[3:0] == 4'hB ? 4'hB : ir[0] ? 4'h1 : 4'h0) : ir[3:0];
wire       ci   = c & (d_op == 4'h2 || d_op == 4'h9);
always @* begin
	d_s = {1'b0, d_a} - {1'b0, d_b} - {8'd0, ci};
	d_h = h; d_v = 0; d_c = c; d_r = d_s[7:0];
	case (d_op)
		4'h0, 4'h1, 4'h2: begin d_c = d_s[8]; d_v = (d_a[7] ^ d_b[7]) & (d_a[7] ^ d_s[7]); end
		4'h4, 4'h5: d_r = d_a & d_b;
		4'h6: d_r = d_b;
		4'h8: d_r = d_a ^ d_b;
		4'hA: d_r = d_a | d_b;
		4'h9, 4'hB: begin
			d_s = {1'b0, d_a} + {1'b0, d_b} + {8'd0, ci};
			d_r = d_s[7:0]; d_c = d_s[8];
			d_v = (d_a[7] ~^ d_b[7]) & (d_a[7] ^ d_s[7]);
			d_h = d_a[4] ^ d_b[4] ^ d_s[4];
		end
		default: ;
	endcase
end

// decimal adjust
reg [7:0] da; reg da_c;
always @* begin
	da = 0; da_c = c;
	if (h || a[3:0] > 4'h9) da = 8'h06;
	if (c || a[7:4] > 4'h9 || (a[7:4] > 4'h8 && a[3:0] > 4'h9)) begin da = da | 8'h60; da_c = 1; end
end
wire [8:0] daa = {1'b0, a} + {1'b0, da};

reg branch;
always @* begin
	case (ir[3:1])
		0: branch = 1;
		1: branch = ~(c | z);
		2: branch = ~c;
		3: branch = ~z;
		4: branch = ~v;
		5: branch = ~n;
		6: branch = ~(n ^ v);
		7: branch = ~(z | (n ^ v));
	endcase
	if (ir[0]) branch = ~branch;
	if (is_bsr) branch = 1;
end

// 16 bit compare of X with {tmp, din}
wire [15:0] w   = {tmp, din};
wire [15:0] cpx = x - w;
wire [15:0] stw = ir[6] ? x : sp;

// ---------------------------------------------------------------- bus
always @* begin
	addr = 16'hFFFF; we = 0; dout = 8'hFF;
	case (st)
		FETCH, OP1, OP2: addr = pc;
		RD, WR:  addr = ea;
		RD2, WR2: addr = ea + 16'd1;
		PUSH, PULL: addr = (st == PULL) ? sp + 16'd1 : sp;
		VEC1: addr = {13'h1FFF, vec, 1'b0};
		VEC2: addr = {13'h1FFF, vec, 1'b1};
		default: ;
	endcase
	case (st)
		WR:  begin we = 1; dout = !ir[7] ? tmp : wide ? stw[15:8] : acc; end
		WR2: begin we = 1; dout = stw[7:0]; end
		PUSH: begin
			we = 1;
			case (cnt)
				0: dout = pc[7:0];
				1: dout = pc[15:8];
				2: dout = x[7:0];
				3: dout = x[15:8];
				4: dout = a;
				5: dout = b;
				default: dout = cc;
			endcase
			if (!frame && ir[7:1] == 7'b0011011) dout = ir[0] ? b : a;   // PSH
		end
		default: ;
	endcase
end

// ---------------------------------------------------------------- execution
wire take = nmi_pend | (irq & ~i & ~late);

task go_pad(input [1:0] k, input [3:0] s); begin st <= PAD; pads <= k - 2'd1; after <= s; end endtask
task load8(input [7:0] q); begin if (acc_b) b <= q; else a <= q; end endtask
task nz8(input [7:0] q); begin n <= q[7]; z <= q == 0; end endtask

task exec8; begin                          // instructions 80-FF with an 8 bit operand
	if (d_op != 4'h1 && d_op != 4'h5) load8(d_r);
	nz8(d_r); v <= d_v; c <= d_c; h <= d_h;
end endtask
task exec16; begin
	if (ir[3:0] == 4'hC) begin n <= cpx[15]; z <= cpx == 0; v <= (x[15] ^ w[15]) & (x[15] ^ cpx[15]); end
	else begin
		if (ir[6]) x <= w; else sp <= w;
		n <= w[15]; z <= w == 0; v <= 0;
	end
end endtask
task start_store; begin                     // flags of a store
	if (wide) begin n <= stw[15]; z <= stw == 0; end else nz8(acc);
	v <= 0;
end endtask

always @(posedge clk) begin
	nmi_old <= nmi;
	if (nmi & ~nmi_old) nmi_pend <= 1;
	if (rst) begin
		st <= VEC1; vec <= 2'd3; i <= 1; nmi_pend <= 0; waiting <= 0; late <= 0; frame <= 0;
		{h, n, z, v, c} <= 0; ir <= 8'h01; cnt <= 0;
	end
	else if (cen) case (st)
		FETCH: begin
			late <= 0;
			if (take) begin
				vec <= nmi_pend ? 2'd2 : 2'd0; nmi_pend <= 0;
				frame <= 1; cnt <= 0; ir <= 8'h01; go_pad(1, PUSH);
			end
			else begin
				ir <= din; pc <= pc + 16'd1; frame <= 0; cnt <= 0;
				casez (din)
					8'h08, 8'h09, 8'h30, 8'h31, 8'h34, 8'h35: go_pad(3, FETCH);
					8'b0011_011?: go_pad(1, PUSH);                       // PSH
					8'b0011_001?: go_pad(2, PULL);                       // PUL
					8'h39: begin cnt <= 5; go_pad(2, PULL); end          // RTS
					8'h3B: begin cnt <= 0; frame <= 1; go_pad(2, PULL); end
					8'h3E: begin frame <= 1; waiting <= 1; go_pad(1, PUSH); end
					8'h3F: begin frame <= 1; vec <= 2'd1; go_pad(1, PUSH); end
					8'b000?_????, 8'b010?_????: go_pad(1, FETCH);
					default: st <= OP1;
				endcase
			end
		end

		OP1: begin
			pc <= pc + 16'd1; tmp <= din;
			if (ir[7:4] == 4'h2 || is_bsr) begin
				ea <= pc + 16'd1 + {{8{din[7]}}, din};
				go_pad(2, is_bsr ? PUSH : FETCH);
			end
			else if (ir[7]) case (ir[5:4])
				0: if (wide) st <= OP2; else begin exec8(); st <= FETCH; end
				1: begin ea <= {8'd0, din}; if (is_store) go_pad(1, WR); else st <= RD; end
				2: begin ea <= x + {8'd0, din}; go_pad(is_store ? 2'd3 : 2'd2, is_store ? WR : is_jsr ? PUSH : RD); end
				3: st <= OP2;
			endcase
			else if (ir[4]) st <= OP2;
			else begin ea <= x + {8'd0, din}; go_pad(2, is_jmp ? FETCH : RD); end
		end

		OP2: begin
			pc <= pc + 16'd1; ea <= w;
			if (ir[7] && ir[5:4] == 0) begin exec16(); st <= FETCH; end
			else if (is_jmp) begin pc <= w; st <= FETCH; end
			else if (is_jsr) go_pad(2, PUSH);
			else if (is_store) go_pad(1, WR);
			else st <= RD;
		end

		PAD: if (pads != 0) pads <= pads - 2'd1;
		else begin
			st <= after;
			if (after == FETCH) case (ir)                                // the work of the instructions without operand
				8'h06: begin {h, i, n, z, v, c} <= a[5:0]; late <= 1; end
				8'h07: a <= cc;
				8'h08: begin x <= x + 16'd1; z <= x == 16'hFFFF; end
				8'h09: begin x <= x - 16'd1; z <= x == 16'h0001; end
				8'h0A: v <= 0;
				8'h0B: v <= 1;
				8'h0C: c <= 0;
				8'h0D: c <= 1;
				8'h0E: begin i <= 0; late <= 1; end
				8'h0F: i <= 1;
				8'h10, 8'h1B: begin a <= d_r; nz8(d_r); v <= d_v; c <= d_c; h <= d_h; end
				8'h11: begin nz8(d_r); v <= d_v; c <= d_c; end
				8'h16: begin b <= a; nz8(a); v <= 0; end
				8'h17: begin a <= b; nz8(b); v <= 0; end
				8'h19: begin a <= daa[7:0]; nz8(daa[7:0]); c <= da_c | daa[8]; end
				8'h30: x <= sp + 16'd1;
				8'h31: sp <= sp + 16'd1;
				8'h34: sp <= sp - 16'd1;
				8'h35: sp <= x - 16'd1;
				8'h6E: pc <= ea;
				default:
					if (ir[7:4] == 4'h2) begin if (branch) pc <= ea; end
					else if (ir[7:5] == 3'b010) begin                    // 40-5F
						if (!no_write) load8(u_r);
						nz8(u_r); v <= u_v; c <= u_c;
					end
					else if (is_bsr || is_jsr) pc <= ea;
			endcase
			else if (after == WR && ir[7]) start_store();
		end

		RD: if (is_rmw) begin
				tmp <= u_r; nz8(u_r); v <= u_v; c <= u_c;
				if (no_write) go_pad(2, FETCH); else go_pad(1, WR);
			end
			else if (wide) begin tmp <= din; st <= RD2; end
			else begin exec8(); st <= FETCH; end
		RD2: begin exec16(); st <= FETCH; end
		WR:  st <= wide ? WR2 : FETCH;
		WR2: st <= FETCH;

		PUSH: begin
			sp <= sp - 16'd1; cnt <= cnt + 3'd1;
			if (frame) begin
				if (cnt == 6) begin
					if (waiting) st <= WAIT;
					else begin i <= 1; go_pad(1, VEC1); end
				end
			end
			else if (is_bsr || is_jsr) begin if (cnt == 1) go_pad(2, FETCH); end
			else go_pad(1, FETCH);                                       // PSH
		end

		PULL: begin
			sp <= sp + 16'd1; cnt <= cnt + 3'd1;
			if (!frame && ir[7:1] == 7'b0011001) begin
				if (ir[0]) b <= din; else a <= din;
				st <= FETCH;
			end
			else case (cnt)
				0: {h, i, n, z, v, c} <= din[5:0];
				1: b <= din;
				2: a <= din;
				3: x[15:8] <= din;
				4: x[7:0] <= din;
				5: pc[15:8] <= din;
				default: begin pc[7:0] <= din; st <= FETCH; end
			endcase
		end

		WAIT: if (take) begin
			waiting <= 0; vec <= nmi_pend ? 2'd2 : 2'd0; nmi_pend <= 0; i <= 1;
			go_pad(1, VEC1);
		end

		VEC1: begin pc[15:8] <= din; st <= VEC2; end
		VEC2: begin pc[7:0] <= din; st <= FETCH; end
		default: st <= FETCH;
	endcase
end

endmodule
