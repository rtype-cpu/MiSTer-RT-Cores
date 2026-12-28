//============================================================================
//  PDP-11/20 processor (KA11) with its published instruction times.
//  Written from DEC's PDP-11/20 Processor Handbook, 1972.
//
//  Each instruction runs in a few clocks and then waits until its time is
//  over. Times are in units of 0.1 us; tick is high for one clock per unit.
//============================================================================
module pdp11 #(parameter [15:0] START = 16'o500)
(
	input             clk,
	input             reset,
	input             hold,        // stop before the next instruction
	input             tick,        // 10 MHz enable
	input             turbo,       // no instruction times, for the test bench

	output reg [15:0] ma,          // address, data comes back two clocks later
	output reg [15:0] md,
	output reg  [1:0] be,
	output reg        we,
	output reg        rd,          // one clock, with the access a device may count
	input      [15:0] q,
	input       [5:0] stall,       // added time of the access in rd or we

	input             irq,         // priority 6
	input      [15:0] vector,
	output reg        iack,
	output reg        rti,         // one clock, an RTI or RTT has finished

	output     [15:0] ipc,         // address of the running instruction
	output     [15:0] r1, r2, r3,
	output reg        halted
);

reg [15:0] R[0:7];
reg [15:0] ir, ea, src, dst, pc0;
reg  [3:0] cc;                    // N Z V C
reg  [2:0] prio;
reg        tbit;
assign ipc = pc0;
assign r1 = R[1];
assign r2 = R[2];
assign r3 = R[3];

wire N = cc[3], Z = cc[2], V = cc[1], C = cc[0];

typedef enum logic [5:0] {
	FETCH, F1, F2, DEC, EA, EA1, EA2, EA3, EA4, OPR1, OPR2,
	SRCDONE, DSTGO, DSTEA, DSTDONE, EXEC, WB, JSR1, JSR2, RTS1, RTS2, RTS3,
	RTI1, RTI2, RTI3, RTI4, TR1, TR2, TR3, TR4, TR5, TR6, WAITS, HALTS
} st_t;
st_t st, ret, oret;

// ---- time of the running instruction ----
reg  [8:0] cost, spent;
wire       ready = turbo || spent >= cost;

// ---- decoding ----
wire       dbl   = ir[14:12] != 0 && ir[14:12] != 7;
wire       bytei = ir[15] && !(ir[14:12] == 6);
wire       sgl   = ir[14:9] == 6'o05 || ir[14:8] == 7'b0001100;    // 0050..0057 and 0060..0063, word and byte
wire       swab  = ir[15:6] == 10'o0003;
wire       jmp   = ir[15:6] == 10'o0001;
wire       jsr   = ir[15:9] == 7'o004;
wire       isbr  = ir[14:11] == 0 && (ir[15] || ir[10:8] != 0);
wire [2:0] sop   = ir[14:12];
wire       is_mov = sop == 1, is_cmp = sop == 2, is_bit = sop == 3, is_bic = sop == 4, is_bis = sop == 5, is_add = sop == 6;
wire [5:0] uop   = ir[11:6];
wire       is_clr = uop == 6'o50, is_tst = uop == 6'o57;

reg  [2:0] em, er;
reg        eb;
wire [15:0] inc = (eb && er < 6) ? 16'd1 : 16'd2;

function [8:0] etime(input [2:0] m, input dstn);
	case (m)
		0: etime = 0;
		1, 2, 4: etime = dstn ? 9'd14 : 9'd15;
		3, 5, 6: etime = dstn ? 9'd26 : 9'd27;
		7: etime = dstn ? 9'd38 : 9'd39;
	endcase
endfunction

reg taken;
always @* case ({ir[15], ir[10:8]})
	4'o01: taken = 1;
	4'o02: taken = !Z;
	4'o03: taken = Z;
	4'o04: taken = N == V;
	4'o05: taken = N != V;
	4'o06: taken = !Z && N == V;
	4'o07: taken = Z || N != V;
	4'o10: taken = !N;
	4'o11: taken = N;
	4'o12: taken = !C && !Z;
	4'o13: taken = C || Z;
	4'o14: taken = !V;
	4'o15: taken = V;
	4'o16: taken = !C;
	4'o17: taken = C;
	default: taken = 0;
endcase

// ---- arithmetic ----
reg [15:0] res;
reg  [3:0] ncc;
reg        wr;                    // the result is written
reg [16:0] t;
always @* begin
	res = 0; ncc = cc; wr = 1; t = 0;
	if (dbl) begin
		case (sop)
			1: begin res = src; ncc[1] = 0; end
			2: begin t = {1'b0, src} - {1'b0, dst}; res = t[15:0]; wr = 0;
				ncc[1] = bytei ? (src[7] ^ dst[7]) & (dst[7] ~^ res[7]) : (src[15] ^ dst[15]) & (dst[15] ~^ res[15]);
				ncc[0] = bytei ? src[7:0] < dst[7:0] : t[16]; end
			3: begin res = src & dst; ncc[1] = 0; wr = 0; end
			4: begin res = ~src & dst; ncc[1] = 0; end
			5: begin res = src | dst; ncc[1] = 0; end
			default: if (!ir[15]) begin t = {1'b0, src} + {1'b0, dst}; res = t[15:0]; ncc[1] = (src[15] ~^ dst[15]) & (src[15] ^ res[15]); ncc[0] = t[16]; end
				else begin t = {1'b0, dst} - {1'b0, src}; res = t[15:0]; ncc[1] = (src[15] ^ dst[15]) & (src[15] ~^ res[15]); ncc[0] = t[16]; end
		endcase
		ncc[3] = bytei ? res[7] : res[15];
		ncc[2] = bytei ? res[7:0] == 0 : res == 0;
	end
	else if (swab) begin
		res = {dst[7:0], dst[15:8]};
		ncc = {res[7], res[7:0] == 0, V, 1'b0};    // V is left alone on the 11/20
	end
	else begin
		case (uop)
			6'o50: begin res = 0; ncc[1:0] = 0; end
			6'o51: begin res = ~dst; ncc[1:0] = 2'b01; end
			6'o52: begin res = dst + 1'd1; ncc[1] = bytei ? dst[7:0] == 8'h7f : dst == 16'h7fff; end
			6'o53: begin res = dst - 1'd1; ncc[1] = bytei ? dst[7:0] == 8'h80 : dst == 16'h8000; end
			6'o54: begin res = -dst; ncc[1] = bytei ? dst[7:0] == 8'h80 : dst == 16'h8000; ncc[0] = bytei ? dst[7:0] != 0 : dst != 0; end
			6'o55: begin res = dst + C; ncc[1] = C && (bytei ? dst[7:0] == 8'h7f : dst == 16'h7fff); ncc[0] = C && (bytei ? &dst[7:0] : &dst); end
			6'o56: begin res = dst - C; ncc[1] = bytei ? dst[7:0] == 8'h80 : dst == 16'h8000; ncc[0] = C && (bytei ? dst[7:0] == 0 : dst == 0); end
			6'o57: begin res = dst; ncc[1:0] = 0; wr = 0; end
			6'o60: begin res = bytei ? {8'd0, C, dst[7:1]} : {C, dst[15:1]}; ncc[0] = dst[0]; end
			6'o61: begin res = bytei ? {8'd0, dst[6:0], C} : {dst[14:0], C}; ncc[0] = bytei ? dst[7] : dst[15]; end
			6'o62: begin res = bytei ? {8'd0, dst[7], dst[7:1]} : {dst[15], dst[15:1]}; ncc[0] = dst[0]; end
			6'o63: begin res = bytei ? {8'd0, dst[6:0], 1'b0} : {dst[14:0], 1'b0}; ncc[0] = bytei ? dst[7] : dst[15]; end
			default: wr = 0;
		endcase
		ncc[3] = bytei ? res[7] : res[15];
		ncc[2] = bytei ? res[7:0] == 0 : res == 0;
		if (uop[5:2] == 4'b1100) ncc[1] = ncc[3] ^ ncc[0];
	end
end

wire [2:0] sm = ir[11:9], sr = ir[8:6], dm = ir[5:3], dr = ir[2:0];
reg  [15:0] nvec;

always @(posedge clk) begin
	we <= 0; rd <= 0; iack <= 0; rti <= 0;
	if (tick && !(&spent)) spent <= spent + 1'd1;
	if (rd | we) cost <= cost + stall;

	case (st)
	FETCH: if (ready && !hold) begin
		spent <= tick; cost <= 0;
		if (irq && prio < 6) begin iack <= 1; nvec <= vector; cost <= 72; st <= TR1; end
		else begin pc0 <= R[7]; ma <= R[7]; rd <= 1; R[7] <= R[7] + 16'd2; st <= F1; end
	end
	F1: st <= F2;
	F2: begin ir <= q; st <= DEC; end
	DEC: begin
		if (dbl) begin
			cost <= 9'd23 + etime(sm, 0) + etime(dm, 1)
			      + ((is_bic | is_bis) ? (dm == 0 ? 9'd6 : 9'd1) : 9'd0) - (((is_cmp | is_bit) && dm != 0) ? 9'd5 : 9'd0);
			em <= sm; er <= sr; eb <= bytei; ret <= SRCDONE; oret <= SRCDONE; st <= EA;
		end
		else if (jmp | jsr) begin
			cost <= (jmp ? 9'd12 : 9'd44) + etime(dm, 1);
			em <= dm; er <= dr; eb <= 0; ret <= jmp ? EXEC : JSR1; st <= dm == 0 ? TR1 : EA; nvec <= 16'o4;
		end
		else if (swab | sgl) begin
			cost <= 9'd23 + etime(dm, 1) - ((is_tst && sgl && dm != 0) ? 9'd5 : 9'd0);
			st <= DSTGO;
		end
		else if (isbr) begin
			cost <= taken ? 9'd26 : 9'd15;
			if (taken) R[7] <= R[7] + {{7{ir[7]}}, ir[7:0], 1'b0};
			st <= FETCH;
		end
		else if (ir[15:3] == 13'o00020) begin cost <= 35; st <= RTS1; end
		else if (ir[15:5] == 11'b00000000101) begin
			cost <= 15;
			cc <= ir[4] ? cc | ir[3:0] : cc & ~ir[3:0];
			st <= FETCH;
		end
		else if (ir == 0) begin cost <= 18; st <= HALTS; end
		else if (ir == 1) begin cost <= 18; st <= WAITS; end
		else if (ir == 2) begin cost <= 48; st <= RTI1; end
		else if (ir == 5) begin cost <= 9'd400; st <= FETCH; end
		else begin
			cost <= 93; st <= TR1;
			nvec <= ir == 3 ? 16'o14 : ir == 4 ? 16'o20 : ir[15:8] == 8'o210 ? 16'o30 : ir[15:8] == 8'o211 ? 16'o34 : 16'o10;
		end
	end

	// ---- operand address: em, er, eb give the mode, ret is the next state ----
	EA: case (em)
		0: st <= ret;
		1: begin ea <= R[er]; st <= EA4; end
		2: begin ea <= R[er]; R[er] <= R[er] + inc; st <= EA4; end
		3: begin ma <= R[er]; rd <= 1; R[er] <= R[er] + 16'd2; st <= EA1; end
		4: begin ea <= R[er] - inc; R[er] <= R[er] - inc; st <= EA4; end
		5: begin ma <= R[er] - 16'd2; rd <= 1; R[er] <= R[er] - 16'd2; st <= EA1; end
		default: begin ma <= R[7]; rd <= 1; R[7] <= R[7] + 16'd2; st <= EA1; end
	endcase
	EA1: st <= EA2;
	EA2: if (em[2:1] == 2'b11) begin
			ea <= q + R[er];
			if (em[0]) begin ma <= q + R[er]; rd <= 1; st <= EA3; end else st <= EA4;
		end
		else begin ea <= q; st <= EA4; end
	EA3: begin em <= 5; st <= EA1; end             // second word of mode 7
	EA4: if (ret == EXEC || ret == JSR1 || ret == WB) st <= ret;
		else begin ma <= ea; rd <= 1; st <= OPR1; end
	OPR1: st <= OPR2;
	OPR2: begin
		if (oret == SRCDONE) src <= !eb ? q : {{8{ea[0] ? q[15] : q[7]}}, ea[0] ? q[15:8] : q[7:0]};
		else                 dst <= !eb ? q : {8'd0, ea[0] ? q[15:8] : q[7:0]};
		st <= oret == SRCDONE ? DSTGO : EXEC;
	end
	SRCDONE: begin                                   // source in a register
		src <= !eb ? R[er] : {{8{R[er][7]}}, R[er][7:0]};
		st <= DSTGO;
	end
	DSTGO: begin
		em <= dm; er <= dr; eb <= bytei && !swab;
		if (dm == 0) begin dst <= (bytei && !swab) ? {8'd0, R[dr][7:0]} : R[dr]; st <= EXEC; end
		else begin ret <= (dbl ? is_mov : (is_clr && !swab)) ? EXEC : DSTDONE; oret <= DSTDONE; st <= EA; end
	end
	EXEC: if (jmp) begin R[7] <= ea; st <= FETCH; end
		else begin
			cc <= ncc;
			if (wr) begin
				if (dm == 0) begin
					if (!eb) R[dr] <= res;
					else if (dbl && is_mov) R[dr] <= {{8{res[7]}}, res[7:0]};
					else R[dr][7:0] <= res[7:0];
				end
				else begin
					ma <= ea; we <= 1;
					md <= eb ? {res[7:0], res[7:0]} : res;
					be <= eb ? {ea[0], ~ea[0]} : 2'b11;
				end
			end
			st <= WB;
		end
	WB: st <= FETCH;

	JSR1: begin ma <= R[6] - 16'd2; R[6] <= R[6] - 16'd2; md <= R[sr]; be <= 3; we <= 1; st <= JSR2; end
	JSR2: begin R[sr] <= R[7]; R[7] <= ea; st <= WB; end
	RTS1: begin R[7] <= R[dr]; ma <= R[6]; rd <= 1; R[6] <= R[6] + 16'd2; st <= RTS2; end
	RTS2: st <= RTS3;
	RTS3: begin R[dr] <= q; st <= FETCH; end

	RTI1: begin ma <= R[6]; rd <= 1; R[6] <= R[6] + 16'd2; st <= RTI2; end
	RTI2: begin ma <= R[6]; rd <= 1; R[6] <= R[6] + 16'd2; st <= RTI3; end
	RTI3: begin R[7] <= q; st <= RTI4; end
	RTI4: begin {prio, tbit, cc} <= q[7:0]; rti <= 1; st <= FETCH; end

	TR1: begin ma <= R[6] - 16'd2; R[6] <= R[6] - 16'd2; md <= {8'd0, prio, tbit, cc}; be <= 3; we <= 1; st <= TR2; end
	TR2: begin ma <= R[6] - 16'd2; R[6] <= R[6] - 16'd2; md <= R[7]; be <= 3; we <= 1; st <= TR3; end
	TR3: begin ma <= nvec; rd <= 1; st <= TR4; end
	TR4: begin ma <= nvec + 16'd2; rd <= 1; st <= TR5; end
	TR5: begin R[7] <= q; st <= TR6; end
	TR6: begin {prio, tbit, cc} <= q[7:0]; st <= FETCH; end

	WAITS: if (irq && prio < 6) st <= FETCH;
	HALTS: halted <= 1;
	default: st <= FETCH;
	endcase

	if (reset) begin
		st <= FETCH; R[7] <= START; prio <= 0; tbit <= 0; cc <= 0; cost <= 0; spent <= 0; halted <= 0; ret <= FETCH;
	end
end

endmodule
