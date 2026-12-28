// A 16-bit SDRAM chip that checks every command against the data sheet (Winbond W9825G6KH, 9.5, 7.x, 11.15, 11.16).
// For simulation only. Written from the data sheet. See README.txt.
module sdram_strict
#(parameter
	CLK_PS   = 20833,        // length of one clock in ps (48 MHz)
	COLS     = 9,            // column bits: 9 for the 32 MB chip, 10 for the 64 MB one
	WORDS    = 16777216,     // words kept, index {BA, row, column}
	MISTER   = 1,            // 1: A12/A11 also act as byte masks, as on the large MiSTer modules
	REF_ROWS = 8192,         // this many refreshes in every 64 ms
	INIT_US  = 200,          // rest from the moment on at which the clock is steady
	OLD_BL   = 1,            // the mode that the core before left in the chip: words in a burst, 1, 2, 4, 8 or 512 (full page). It holds until a valid mode set
	OLD_CL   = 2,            // and its CAS latency
	HOLD     = 8,            // so many clocks the last word stays on the data lines when nobody drives them
	SPOIL    = 1,            // what a row that was opened too early does: 0 nothing, 1 random words, 2 gets the words of the row before for good
	SPOIL_PC = 100,          // chance in percent that it does
	SAY      = 3,            // how many times each broken rule is printed
	REPORT   = 0             // totals every so many clocks (0: only at the end, when your program calls top->final())
)
(
	input        clk,        // the clock AT THE CHIP: give ~clk if the core sends the inverted clock
	input [12:0] A, input [1:0] BA, inout [15:0] DQ, input DQML, DQMH,
	input        nCS, nRAS, nCAS, nWE, CKE,
	input        unlocked        // 1: the clock is not steady yet (~pll_locked). The chip understands nothing and every command is lost. May be left open
);
// limits in ps: [0] the -6 grade, below it no chip in use is promised to work; [1] the slowest grades (-7, -75)
function automatic longint lim(input integer what, input integer slow);
	case (what)
		0: lim = slow ? 20000 : 18000;      // tRCD
		1: lim = slow ? 20000 : 18000;      // tRP
		2: lim = slow ? 45000 : 42000;      // tRAS
		3: lim = slow ? 65000 : 60000;      // tRC, also refresh to anything (tRFC)
		default: lim = 0;
	endcase
endfunction
localparam integer NR = 21;
integer unsigned hard[0:NR-1]; integer unsigned slow[0:NR-1];
reg [31:0] bad = 0, tight = 0, refs = 0, early = 0;    // all broken rules, those only slow chips mind, refreshes, rows opened before the old one was closed
reg [15:0] mem[0:WORDS-1];
integer spoil = SPOIL, spoil_pc = SPOIL_PC;      // may be changed while running
integer old_bl = OLD_BL, old_cl = OLD_CL;        // count until the clock is steady

function string name(input integer r);
	case (r)
		0: name = "tRCD, row to column";              1: name = "tRP, close to open/refresh";
		2: name = "tRAS, open to close";              3: name = "tRC, open to open";
		4: name = "tRFC, after a refresh";            5: name = "tWR, last write to close";
		6: name = "tRRD, row to row in other banks";  7: name = "tRSC, after mode set";
		8: name = "tRAS max, row open over 100 us";   9: name = "refresh, too few in 64 ms";
		10: name = "bank already open";               11: name = "bank not open";
		12: name = "burst with automatic precharge interrupted";
		13: name = "start: no rest, precharge, 8 refreshes and mode set";
		14: name = "start: byte masks not high during the rest";
		15: name = "refresh or mode set with a row open";
		16: name = "write while read data is on the bus";
		17: name = "read word masked";
		18: name = "DQM pins differ from A12/A11";
		20: name = "command before the clock was steady, lost";
		default: name = "other: CKE low, burst stop, unknown mode";
	endcase
endfunction

longint t = 0, t0 = 0;                       // clocks; the clock at which the clock was steady
reg first = 1; integer hold = 0;
longint t_act[0:3], t_pre[0:3], t_any = -1000, t_ref = -1000, t_mrs = -1000, t_wr[0:3];
reg [3:0] open = 0, brk = 0, ap = 0;         // ap: closes by itself at t_pre
reg [12:0] row[0:3], last[0:3];
reg mode = 0, pall = 0, up = 0; integer nref0 = 0;
reg [2:0] cl = 2; reg [10:0] bl = 1; reg wsingle = 1;
reg [10:0] left = 0; reg isrd = 0, isap = 0; reg [1:0] b = 0; reg [9:0] col = 0; reg rbrk = 0; reg [12:0] rrow = 0;
reg [15:0] p_d[0:3]; reg [3:0] p_v = 0;      // words on their way out
reg [15:0] out = 0; reg oe = 0; reg [1:0] m1 = 0; reg skip = 0;
longint rt[0:8191]; integer ri = 0; integer said[0:NR-1];
wire [3:0] cmd = {nCS, nRAS, nCAS, nWE};
assign DQ = oe || (hold > 0 && cmd != 4'b0100 && (left == 0 || isrd)) ? out : 16'hZZZZ;
wire [1:0] msk = {DQMH, DQML} | (MISTER ? A[12:11] : 2'b00);
integer i;
initial begin
	for (i = 0; i < NR; i = i + 1) begin hard[i] = 0; slow[i] = 0; said[i] = 0; end
	for (i = 0; i < 4; i = i + 1) begin t_act[i] = -1000; t_pre[i] = -1000; t_wr[i] = -1000; row[i] = 0; last[i] = 0; end
	for (i = 0; i < 8192; i = i + 1) rt[i] = 0;
end

task automatic hit(input integer r, input reg only_slow);
	if (only_slow) begin slow[r] = slow[r] + 1; tight = tight + 1; end else begin hard[r] = hard[r] + 1; bad = bad + 1; end
	if (said[r] < SAY) begin said[r] = said[r] + 1;
		$display("SDRAM clock %0d (%0d us): %s%s", t, t * CLK_PS / 1000000, name(r), only_slow ? " (only too short for -7/-75 chips)" : ""); end
endtask
task automatic need(input integer r, input integer what, input longint since);
	if ((t - since) * CLK_PS < lim(what, 0)) hit(r, 0); else if ((t - since) * CLK_PS < lim(what, 1)) hit(r, 1);
endtask
// a bank must be closed for tRP. bk is a bank
task automatic rested(input integer bk, output reg ok);
	ok = (t - t_pre[bk]) * CLK_PS >= lim(1, 0);
	need(1, 1, t_pre[bk]);
endtask
function automatic integer at(input [1:0] bk, input [12:0] r, input [9:0] c);
	at = COLS == 10 ? {bk, r, c} : {bk, r, c[8:0]};
endfunction
function automatic [9:0] nxt(input [9:0] c);  // sequential, no carry out of the burst
	nxt = bl == 1 ? c : bl == 2 ? {c[9:1], ~c[0]} : bl == 4 ? {c[9:2], c[1:0] + 2'd1} :
	      bl == 8 ? {c[9:3], c[2:0] + 3'd1} : COLS == 10 ? c + 10'd1 : {c[9], c[8:0] + 9'd1};
endfunction
task automatic put(input [1:0] bk, input [12:0] r, input [9:0] c, input reg lost);
	integer x; x = at(bk, r, c);
	if (!lost && x < WORDS) begin if (!msk[0]) mem[x][7:0] = DQ[7:0]; if (!msk[1]) mem[x][15:8] = DQ[15:8]; end
endtask

reg ok, okk; integer k, n0, n1; reg [9:0] cc;
always @(posedge clk) if (unlocked === 1'b1) begin
	// nothing is understood. What the core sends now is lost, the mode of the core before stays
	if (t > 1 && !cmd[3] && cmd[2:0] != 3'b111) hit(20, 0);
	oe <= 0; hold <= 0; p_v = 0; left = 0; open = 0; ap = 0; brk = 0; mode = 0; pall = 0; up = 0; nref0 = 0; first = 1; m1 = msk;
	t = t + 1;
	if (REPORT != 0 && (t == 400000 || t % REPORT == 0)) report;
end else begin
	if (first) begin first = 0; t0 = t; bl = old_bl == 512 ? 11'd1 << COLS : old_bl[10:0]; cl = old_cl[2:0]; wsingle = 1; end
	// rows that close by themselves
	for (k = 0; k < 4; k = k + 1) if (ap[k] && t >= t_pre[k]) begin ap[k] = 0; open[k] = 0; end
	// words that leave the chip: a word sent at this edge is taken by the core at the next one
	oe <= 0; if (hold > 0) hold <= hold - 1;
	if (p_v[0]) begin
		oe <= 1; hold <= HOLD; out <= p_d[0];
		if (m1 != 0) begin hit(17, 0); if (m1[0]) out[7:0] <= $random; if (m1[1]) out[15:8] <= $random; end
	end
	p_v = p_v >> 1; for (k = 0; k < 3; k = k + 1) p_d[k] = p_d[k+1];

	if (t > 1 && !CKE) hit(19, 0);
	if (!up && !pall) begin
		if (cmd[3] || cmd[2:0] == 3'b111) begin if (t > 1 && (t - t0) * CLK_PS < longint'(INIT_US) * 1000000 && {DQMH, DQML} != 2'b11) begin slow[14] = slow[14] + 1; tight = tight + (slow[14] == 1); end end
		else if (t > 1 && (t - t0) * CLK_PS < longint'(INIT_US) * 1000000) hit(13, 0);
	end

	// the burst goes on, unless a new command takes over below
	skip = !cmd[3] && (cmd[2:0] == 3'b101 || cmd[2:0] == 3'b100);
	if (left != 0) begin
		if (skip) begin if (isap) hit(12, 0); left = 0; end
		else begin
			if (isrd) begin p_d[cl-2] = rbrk ? $random : at(b, rrow, col) < WORDS ? mem[at(b, rrow, col)] : 16'h0; p_v[cl-2] = 1; end
			else begin put(b, rrow, col, rbrk); t_wr[b] = t; end
			col = nxt(col); left = left - 1'd1;
		end
	end

	if (!cmd[3] && cmd[2:0] != 3'b111 && t > 1) begin
		if (cmd[2:0] != 3'b000 || mode) if (t - t_mrs < 2) hit(7, 0);
		need(4, 3, t_ref);
		case (cmd[2:0])
		3'b011: begin                                            // open a row
			if (!mode) hit(13, 0);
			if (open[BA] && !ap[BA]) hit(10, 0);
			rested(BA, ok);
			if (open[BA] || !ok) early = early + 1;
			need(3, 3, t_act[BA]);
			if (t - t_any < 2) hit(6, 0);
			okk = open[BA] || !ok; brk[BA] = 0;
			if (okk && spoil != 0 && ($urandom % 100) < spoil_pc) begin
				if (spoil == 1) brk[BA] = 1;
				else for (k = 0; k < (1 << COLS); k = k + 1) begin n0 = at(BA, row[BA], k[9:0]); n1 = at(BA, A, k[9:0]); if (n0 < WORDS && n1 < WORDS) mem[n1] = mem[n0]; end
			end
			open[BA] = 1; ap[BA] = 0; row[BA] = A; t_act[BA] = t; t_any = t;
		end
		3'b101, 3'b100: begin                                    // read, write
			if (!open[BA] || ap[BA]) hit(11, 0);
			need(0, 0, t_act[BA]);
			if (MISTER && {DQMH, DQML} != A[12:11]) hit(18, 0);
			b = BA; rrow = row[BA]; rbrk = brk[BA]; col = {A[9] & (COLS == 10), A[8:0]}; isrd = cmd[0]; isap = A[10];
			left = isrd ? bl : wsingle ? 4'd1 : bl;
			if (isap) begin                                      // closes by itself: after the burst, for a write two clocks after its last word
				ap[BA] = 1; t_pre[BA] = isrd ? t + bl : t + left + 1;
				if ((t_pre[BA] - t_act[BA]) * CLK_PS < lim(2, 0)) hit(2, 0); else if ((t_pre[BA] - t_act[BA]) * CLK_PS < lim(2, 1)) hit(2, 1);
			end
			if (isrd) begin
				p_v[cl-2] = 1; p_d[cl-2] = rbrk ? $random : at(b, rrow, col) < WORDS ? mem[at(b, rrow, col)] : 16'h0;
			end
			else begin if (oe || p_v != 0) hit(16, 0); p_v = 0; oe <= 0; put(b, rrow, col, rbrk); t_wr[BA] = t; hold <= 0; end
			left = left - 1'd1; col = nxt(col);
		end
		3'b010: begin                                            // close one or all
			for (k = 0; k < 4; k = k + 1) if (A[10] || BA == k) begin
				if (open[k]) begin
					if (ap[k]) hit(12, 0);
					need(2, 2, t_act[k]);
					if (t - t_wr[k] < 2) hit(5, 0);
					if (b == k && left != 0) left = 0;
					open[k] = 0; ap[k] = 0; t_pre[k] = t;
				end
				else if (t - t_pre[k] > 0) t_pre[k] = t;
			end
			if (A[10]) pall = 1;
		end
		3'b001: begin                                            // refresh
			if (open != 0 && ap != open) hit(15, 0);
			ok = 1; for (k = 0; k < 4; k = k + 1) if (ap[k] || (t - t_pre[k]) * CLK_PS < lim(1, 0)) ok = 0;
			n0 = 0; for (k = 1; k < 4; k = k + 1) if (t_pre[k] > t_pre[n0]) n0 = k;
			need(1, 1, t_pre[n0]);
			n1 = 0; for (k = 1; k < 4; k = k + 1) if (t_act[k] > t_act[n1]) n1 = k;
			need(3, 3, t_act[n1]);
			if (!ok) early = early + 1;
			if (!pall) hit(13, 0);
			if (!mode || !up) nref0 = nref0 + 1;
			t_ref = t; refs = refs + 1;
			if (up) begin
				// the refresh REF_ROWS turns ago may not be more than 64 ms old
				if (rt[ri] != 0 && (t - rt[ri]) * CLK_PS > 64'd64000000000) hit(9, 0);
				rt[ri] = t; ri = ri == REF_ROWS - 1 ? 0 : ri + 1;
			end
		end
		3'b000: begin                                            // mode set
			if (open != 0) hit(15, 0);
			for (k = 0; k < 4; k = k + 1) if ((t - t_pre[k]) * CLK_PS < lim(1, 0)) begin hit(1, 0); k = 4; end
			if (!pall) hit(13, 0);
			t_mrs = t;
			if ((A[2:0] > 3 && A[2:0] != 7) || A[3] || (A[6:4] != 2 && A[6:4] != 3) || A[8:7] != 0) hit(19, 0);     // not valid: the old mode stays
			else begin cl = A[4] ? 3'd3 : 3'd2; bl = A[2:0] == 7 ? 11'd1 << COLS : 11'd1 << A[1:0]; wsingle = A[9]; mode = 1; end
		end
		3'b110: hit(19, 0);                                      // burst stop
		default: ;
		endcase
		// the first row that is opened ends the start: 8 refreshes are asked for before or after the mode set
		if (cmd[2:0] == 3'b011 && !up) begin up = 1; if (nref0 < 2) hit(13, 0); else if (nref0 < 8) hit(13, 1); for (k = 0; k < REF_ROWS; k = k + 1) rt[k] = 0; end
	end
	for (k = 0; k < 4; k = k + 1) if (open[k] && !ap[k] && (t - t_act[k]) * CLK_PS == longint'(100000 * 1000 / CLK_PS + 1) * CLK_PS) hit(8, 0);
	// time without any refresh: all that may be owed at once is 64 ms, long before that something is wrong
	if (up && refs != 0 && t - t_ref == 64'd64000000000 / CLK_PS) hit(9, 0);
	m1 = msk;
	t = t + 1;
	if (REPORT != 0 && (t == 400000 || t % REPORT == 0)) report;
end

task report;
	$display("SDRAM: %0d clocks, %0d refreshes (%0.1f in 64 ms), %0d rules broken, %0d more only for -7/-75 chips, %0d rows opened too early", t, refs, 64.0e9 / CLK_PS * refs / (t + 1), bad, tight, early);
	for (integer r = 0; r < NR; r = r + 1) if (hard[r] != 0 || slow[r] != 0) $display("  %-58s %0d, slow chips %0d", name(r), hard[r], slow[r]);
endtask
final report;
endmodule
