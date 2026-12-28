//
// Second sound board of Cinematronics / Leland (Redline Racer): 80186 at 8 MHz, 16 KB RAM, 128 KB ROM,
// three 8254, eight converters with a volume each. The processor is the 8086 of cpu8086.sv, here with
// the parts of the 80186 that the program uses: interrupt controller, three timers, two DMA channels.
//
module snd186
(
	input             clk, reset, pause,
	input             as_mame,      // simulation only

	input             rom_we,       // loading
	input      [16:0] rom_wa,
	input       [7:0] rom_wd,
	output reg        rom_req,      // stays until rom_ok
	output reg [16:1] rom_a,
	input             rom_ok,
	input      [16:1] rom_t,        // address of the word
	input      [15:0] rom_d,

	input       [7:0] ctl,          // port F0: 7 /reset, 6 /NMI, 5 INT0
	input      [15:0] cmd,
	output reg  [7:0] resp,

	output reg        dac_we,       // for the tests
	output reg [18:0] dac_info,
	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// clk = 57.2727 MHz. 8 MHz = 44/315, 7 MHz = 11/90. An 80186 needs about three quarters of the clocks
// of an 8086 for this program, so the 8086 gets 10.5 MHz = 11/60 to be as fast.
`ifdef SND_FAST
localparam X = 4;           // simulation with a quarter of the clock
`else
localparam X = 1;
`endif
reg [8:0] a8 = 0; reg [6:0] a7 = 0; reg [5:0] ac = 0; reg [1:0] d8 = 0;
reg       ce8 = 0, ce7 = 0, tmr_ce = 0, ce4 = 0, cce0 = 0;
reg [5:0] steal = 0;
wire      dma_go;
always @(posedge clk) if (pause) {ce8, ce7, tmr_ce, ce4, cce0} <= 0;
else begin
	ce8 <= a8 >= 315 - 44*X; a8 <= a8 >= 315 - 44*X ? a8 - (315 - 44*X) : a8 + 44*X;
	ce7 <= a7 >= 90 - 11*X;  a7 <= a7 >= 90 - 11*X  ? a7 - (90 - 11*X)  : a7 + 11*X;
	cce0 <= ac >= 60 - 11*X; ac <= ac >= 60 - 11*X ? ac - (60 - 11*X) : ac + 11*X;
	if (ce8) d8 <= d8 + 1'd1;
	ce4 <= ce8 & d8[0]; tmr_ce <= ce8 & (&d8);
end
wire      rom_wait;
wire      cce = cce0 & steal == 0 & ~rom_wait;     // a DMA transfer takes the bus for 8 clocks
always @(posedge clk) if (dma_go) steal <= 6'd57 / X; else if (steal != 0) steal <= steal - 1'd1;
wire      pit_ce = as_mame ? ce7 : ce4;

////////////////////   PROCESSOR   ////////////////////

reg         hold_n = 0;
always @(posedge clk) if (cce0 | reset) hold_n <= ctl[7] & ~reset;
wire [19:0] a /* verilator public_flat_rd */;
reg  [15:0] din;
wire [15:0] dout;
wire  [1:0] be;
wire        mrd, mwr, io, inta, t3;
wire        p_start; wire [7:0] p_byte;
wire        intr;
cpu8086 cpu
(
	.clk(clk), .ce(cce | ~hold_n), .reset_n(hold_n), .addr(a), .din(din), .dout(dout), .be(be), .rd(mrd), .wr(mwr), .io(io), .inta(inta),
	.t1(), .t3(t3), .intr(intr), .nmi(~ctl[6] & ~as_mame),
	.go(1'b1), .idle(), .p_start(p_start), .p_int(), .p_pop(), .p_mrm(), .p_flush(), .p_ereq(), .p_odd(), .p_byte(p_byte), .p_cl()
);
wire wr  /* verilator public_flat_rd */ = mwr & cce;
wire rd  = mrd & t3 & cce;
wire s_per = ~io & a[19:8] >= 12'h010 & a[19:8] < 12'h013;      // chip selects 1000-12FF
wire s_reg = ~io & a[19:8] == 12'h013;                          // the 80186's own registers
wire s_ram = ~io & a[19:17] == 0 & ~s_per & ~s_reg;
wire s_rom = ~io & (&a[19:17]);
wire [1:0] sel = a[9:8];

wire [15:0] ram_q, rom_q;
genvar i;
generate for (i = 0; i < 2; i = i + 1) begin : lane
	dpram #(13) ram (.clk(clk), .a_addr(a[13:1]), .a_din(dout[i*8 +: 8]), .a_we(wr & s_ram & be[i]), .a_q(ram_q[i*8 +: 8]),
		.b_addr(13'd0), .b_din(8'd0), .b_we(1'b0), .b_q());
end endgenerate

////////////////////   TIMER CHIPS, LATCHES   ////////////////////

wire [7:0] pit_q[3];
wire [2:0] rise[3];
generate for (i = 0; i < 3; i = i + 1) begin : pit
	localparam [1:0] AT = i == 0 ? 2'd1 : i == 1 ? 2'd1 : 2'd2;
	wire s = s_per & sel == AT & a[7] == (i == 1) & be[0];       // 1100, 1180, 1200
	i8254 p (.clk(clk), .reset(~hold_n), .ce(pit_ce), .wr(wr & s), .rd(rd & s), .a(a[2:1]), .d(dout[7:0]), .q(pit_q[i]), .rise(rise[i]));
end endgenerate

// one bit for each converter: wants its next sample
reg  [5:0] want;            // converter 0 .. 4, 5-7
wire       out_cpu = wr & io & a[15:14] == 2'b01;
reg        dma_out; reg [15:0] dma_a; reg [7:0] dma_d;
wire       o_we = out_cpu | dma_out;
wire [15:0] o_a = dma_out ? dma_a : a[15:0];
wire  [7:0] o_d = dma_out ? dma_d : o_a[0] ? dout[15:8] : dout[7:0];
wire  [2:0] o_n = o_a[11:9];
always @(posedge clk) begin
	if (o_we) begin
		if (o_n < 5) want[o_n] <= 0; else if (o_n == 5 | ~as_mame) want[5] <= 0;
		if (as_mame & o_a[13:12] == 2'b10) want[0] <= 0;         // MAME: these clear the request of channel 0 too
		if (as_mame & o_a[13:12] == 2'b11) want[1] <= 0;
	end
	if (rise[0][0]) want[0] <= 1; if (rise[0][1]) want[1] <= 1; if (rise[0][2]) want[2] <= 1;
	if (rise[1][0]) want[3] <= 1; if (rise[1][1]) want[4] <= 1; if (rise[2][0]) want[5] <= 1;
	if (~hold_n) want <= 0;
	if (wr & s_per & sel == 0 & a[7] & be[0]) resp <= dout[7:0];
	if (reset) resp <= 0;
end

////////////////////   80186: TIMERS   ////////////////////

wire [6:0] ra = a[7:1];                     // register: address in the block / 2
wire       rw = wr & s_reg;
reg [15:0] tcnt[3], tmax[3], tmb[3]; reg [15:0] tcon[3];
reg  [2:0] tirq;
wire [2:0] tack;
integer k;
always @(posedge clk) begin
	for (k = 0; k < 3; k = k + 1) begin
		if (tmr_ce & tcon[k][15]) begin
			if (tcnt[k] + 16'd1 == tmax[k]) begin
				tcnt[k] <= 0; tcon[k][5] <= 1;
				if (tcon[k][13]) tirq[k] <= 1;
				if (~tcon[k][0]) tcon[k][15] <= 0;
			end
			else tcnt[k] <= tcnt[k] + 16'd1;
		end
		if (tack[k]) tirq[k] <= 0;
		if (rw & a[7:3] == 5'b01010 + k[4:0]) case (a[2:1])      // 50, 58, 60
			0: tcnt[k] <= dout;
			1: tmax[k] <= dout;
			2: tmb[k]  <= dout;
			3: begin tcon[k] <= dout; if (~dout[14]) tcon[k][15] <= tcon[k][15]; end
		endcase
		if (~hold_n) begin tcon[k] <= 0; tcnt[k] <= 0; end
	end
	if (rw & a[7:0] == 8'h30) tirq <= dout[2:0];
	if (~hold_n) tirq <= 0;
end

////////////////////   80186: INTERRUPTS   ////////////////////

// sources in the order of the mask register: timers, -, DMA 0, DMA 1, INT0 .. INT3
reg  [7:0] mask, isv, edg;
reg  [2:0] prio[8];
reg  [2:0] pm;
wire [7:0] req = {edg[7:2], 1'b0, |tirq};
reg  [7:0] best_v;
reg        some, some_r; reg [2:0] best, best_r, isp;
integer n, m;
always @(*) begin
	// a source has to be more important than everything in service
	isp = 0; some = 0; best = 0;
	for (n = 7; n >= 0; n = n - 1)
		if (req[n] & ~mask[n] & prio[n] <= pm & (~some | prio[n] <= prio[best])) begin some = 1; best = n[2:0]; end
	for (m = 0; m < 8; m = m + 1) if (isv[m] & prio[m] <= prio[best]) some = 0;
end
assign intr = some_r;
always @(*) case (best_r)
	0: best_v = tirq[0] ? 8'h08 : tirq[1] ? 8'h12 : 8'h13;
	default: best_v = 8'h08 + {5'd0, best_r};                    // 0A 0B 0C 0D 0E 0F
endcase
reg        inta_o = 0, second = 0; reg [7:0] vec;
wire       ack1 = inta & ~inta_o & ~second & cce;
wire       poll = rd & s_reg & a[7:0] == 8'h24 & some_r;
wire       take = ack1 | poll;
assign tack = take & best_r == 0 ? (tirq[0] ? 3'b001 : tirq[1] ? 3'b010 : 3'b100) : 3'b000;
reg        int0_o = 0; reg dma_i0, dma_i1;
reg  [2:0] top;             // most important one in service
integer e;
always @(*) begin top = 0; for (e = 7; e >= 0; e = e - 1) if (isv[e] & (~isv[top] | prio[e] <= prio[top])) top = e[2:0]; end
always @(posedge clk) begin
	some_r <= some; best_r <= best;
	if (cce) begin
		inta_o <= inta;
		if (inta & ~inta_o) second <= ~second;
	end
	if (ack1) vec <= best_v;
	if (take) begin isv[best_r] <= 1; edg[best_r] <= 0; some_r <= 0; end
	int0_o <= ctl[5];
	if (ctl[5] & ~int0_o) edg[4] <= 1;
	if (dma_i0) edg[2] <= 1;
	if (dma_i1) edg[3] <= 1;
	// the timers for the loudness of the converters 3 to 7 (MAME has them nowhere)
	if (~as_mame) begin
		if (rise[1][2]) edg[5] <= 1; if (rise[2][1]) edg[6] <= 1; if (rise[2][2]) edg[7] <= 1;
	end
	if (rw) case (a[7:0])
		8'h22: if (dout[15]) isv[top] <= 0;
		       else case (dout[4:0]) 5'h08, 5'h12, 5'h13: isv[0] <= 0; default: isv[dout[2:0]] <= 0; endcase
		8'h28: mask <= dout[7:0];
		8'h2A: pm <= dout[2:0];
		8'h2C: isv <= dout[7:0];
		8'h2E: edg[3:2] <= dout[3:2];
		8'h32: begin mask[0] <= dout[3]; prio[0] <= dout[2:0]; end
		8'h34, 8'h36, 8'h38, 8'h3A, 8'h3C, 8'h3E: begin mask[a[3:1]] <= dout[3]; prio[a[3:1]] <= dout[2:0]; end
		default: ;
	endcase
	if (~hold_n) begin mask <= 8'hFD; isv <= 0; edg <= 0; pm <= 7; second <= 0; inta_o <= 0; int0_o <= ~as_mame; some_r <= 0; end
end

////////////////////   80186: DMA, MEMORY TO CONVERTER   ////////////////////

reg [19:0] src[2]; reg [15:0] dst[2], left[2]; reg [15:0] dcon[2];
reg        dhlt = 0, nmi_o = 0;
reg  [2:0] dst_n = 0; reg dch = 0;
wire [1:0] can = {dcon[1][1] & want[1], dcon[0][1] & want[0]} & {2{~dhlt}};
assign     dma_go = dst_n == 0 & ce8 & |can & ~dma_out;
wire [16:0] dma_ra = src[dch][16:0];
wire        dma_ok;                     // the byte is there
wire [15:0] rom_bq;
always @(posedge clk) begin
	dma_out <= 0; dma_i0 <= 0; dma_i1 <= 0;
	if (dma_go) begin dch <= ~can[0]; dst_n <= 1; end
	else if (dst_n != 0) begin
		if (dst_n != 5'd4 | dma_ok) dst_n <= dst_n + 1'd1;
		if (dst_n == 5) begin
			dma_out <= 1; dma_a <= dst[dch]; dma_d <= src[dch][0] ? rom_bq[15:8] : rom_bq[7:0];
			src[dch] <= src[dch] + dcon[dch][10]; left[dch] <= left[dch] - 1'd1;
			if (left[dch] == 1 & dcon[dch][9]) begin
				dcon[dch][1] <= 0;
				if (dcon[dch][8]) begin if (dch) dma_i1 <= 1; else dma_i0 <= 1; end
			end
			dst_n <= 0;
		end
	end
	if (rw & a[7:5] == 3'b110) case (a[3:0])
		4'h0: src[a[4]][15:0]  <= dout;
		4'h2: src[a[4]][19:16] <= dout[3:0];
		4'h4: dst[a[4]]  <= dout;
		4'h8: left[a[4]] <= dout;
		4'hA: begin dcon[a[4]] <= dout; if (~dout[2]) dcon[a[4]][1] <= dcon[a[4]][1]; end
		default: ;
	endcase
	nmi_o <= ctl[6];
	if (nmi_o & ~ctl[6] & ~as_mame) dhlt <= 1;
	if (cce & p_start & p_byte == 8'hCF) dhlt <= 0;             // IRET
	if (rw & a[7:0] == 8'h30) dhlt <= dout[15];
	if (~hold_n) begin dcon[0] <= 0; dcon[1] <= 0; dhlt <= 0; dst_n <= 0; end
end

// 128 KB ROM. In the core it is in the SDRAM; the 1024 words read last are kept here, and the processor
// waits for the others. The simulation of the board alone has it in a memory of its own.
`ifdef SND_FAST
generate for (i = 0; i < 2; i = i + 1) begin : rom
	dpram #(16) r (.clk(clk), .a_addr(rom_we ? rom_wa[16:1] : a[16:1]), .a_din(rom_wd), .a_we(rom_we & rom_wa[0] == i), .a_q(rom_q[i*8 +: 8]),
		.b_addr(dma_ra[16:1]), .b_din(8'd0), .b_we(1'b0), .b_q(rom_bq[i*8 +: 8]));
end endgenerate
assign rom_wait = 0, dma_ok = 1;
always @(*) begin rom_req = 0; rom_a = 0; end
`else
wire        want_r = s_rom & mrd;
reg         r1 = 0, own_d = 0, filled = 0, there = 0, d_have = 0;
reg  [16:1] a1;
reg  [15:0] d_w;
wire [22:0] cq;                             // in use, upper address, word
wire        same = r1 & want_r & a1 == a[16:1];
wire        hit  = same & ~filled & cq[22] & cq[21:16] == a1[16:11];
wire        miss = same & ~filled & ~hit;
wire        come = rom_ok & rom_t == rom_a;   // not one that was asked for before a reset
wire        fill = come & ~own_d;
dpram #(10, 23) cache (.clk(clk), .a_addr(a[10:1]), .a_din(23'd0), .a_we(1'b0), .a_q(cq),
	.b_addr(rom_we ? rom_wa[10:1] : rom_a[10:1]), .b_din(rom_we ? 23'd0 : {1'b1, rom_a[16:11], rom_d}), .b_we(rom_we | fill), .b_q());
assign rom_q    = cq[15:0];
assign rom_bq   = d_w;
assign rom_wait = want_r & t3 & ~(there & same);
assign dma_ok   = d_have;
always @(posedge clk) begin
	a1 <= a[16:1]; r1 <= want_r; filled <= fill;
	there <= hit;
	if (~rom_req) begin
		if (dst_n != 0 & ~d_have)    begin rom_req <= 1; own_d <= 1; rom_a <= dma_ra[16:1]; end
		else if (miss)               begin rom_req <= 1; own_d <= 0; rom_a <= a1; end
	end
	else if (come) begin
		rom_req <= 0;
		if (own_d) begin d_w <= rom_d; d_have <= 1; end
	end
	if (dst_n == 0) d_have <= 0;
	if (reset) begin rom_req <= 0; d_have <= 0; end
end
`endif

////////////////////   READING   ////////////////////

reg [15:0] rq;
always @(*) begin
	rq = 16'h0000;
	case (a[7:0])
		8'h24: rq = {some_r, 7'd0, best_v};
		8'h26: rq = {some_r, 7'd0, best_v};
		8'h28: rq = {8'd0, mask};
		8'h2A: rq = {13'd0, pm};
		8'h2C: rq = {8'd0, isv};
		8'h2E: rq = {8'd0, req};
		8'h30: rq = {dhlt, 12'd0, tirq};
		8'h32: rq = {12'd0, mask[0], prio[0]};
		8'h34, 8'h36, 8'h38, 8'h3A, 8'h3C, 8'h3E: rq = {12'd0, mask[a[3:1]], prio[a[3:1]]};
		8'h50: rq = tcnt[0]; 8'h52: rq = tmax[0]; 8'h54: rq = tmb[0]; 8'h56: rq = tcon[0];
		8'h58: rq = tcnt[1]; 8'h5A: rq = tmax[1]; 8'h5C: rq = tmb[1]; 8'h5E: rq = tcon[1];
		8'h60: rq = tcnt[2]; 8'h62: rq = tmax[2]; 8'h66: rq = tcon[2];
		8'hC0, 8'hD0: rq = src[a[4]][15:0];
		8'hC2, 8'hD2: rq = {12'd0, src[a[4]][19:16]};
		8'hC4, 8'hD4: rq = dst[a[4]];
		8'hC8, 8'hD8: rq = left[a[4]];
		8'hCA, 8'hDA: rq = dcon[a[4]];
		default: ;
	endcase
end
always @(posedge clk) begin
	din <= 16'hFFFF;
	if (inta)       din <= {8'h00, vec};
	else if (s_rom) din <= rom_q;
	else if (s_ram) din <= ram_q;
	else if (s_reg) din <= rq;
	else if (s_per) case ({sel, a[7]})
		0: din <= {9'd0, want[5:2], 3'd0};
		1: din <= cmd;
		2: din <= {8'hFF, pit_q[0]};
		3: din <= {8'hFF, pit_q[1]};
		4: din <= {8'hFF, pit_q[2]};
		default: ;
	endcase
end

////////////////////   CONVERTERS   ////////////////////

// Sample times loudness for each, added with equal weight. Behind them, as on the next sound board of
// this maker: 1 uF with 36 K (4 Hz), low pass of two stages at 5.3 kHz.
reg  [7:0] smp[8], vol[8];
reg  [2:0] ci = 0;
reg [15:0] pr; reg [18:0] acc, sum;
integer c;
always @(posedge clk) begin
	dac_we <= o_we; dac_info <= {o_n, o_a[8:1], o_d};
	if (o_we) begin smp[o_n] <= o_d; vol[o_n] <= o_a[8:1]; end
	if (~hold_n) for (c = 0; c < 8; c = c + 1) begin smp[c] <= 0; vol[c] <= 0; end
	ci <= ci + 1'd1;
	pr <= smp[ci] * vol[ci];
	acc <= ci == 1 ? {3'd0, pr} : acc + pr;
	if (ci == 1) sum <= acc;
end
reg signed [37:0] dc = 0, l1 = 0, l2 = 0;                       // 20 bits and 18 below the point
wire signed [20:0] ac0 = $signed({2'b0, sum}) - $signed({dc[37], dc[37:18]});
wire signed [20:0] e1  = ac0 - $signed({l1[37], l1[37:18]});
wire signed [20:0] e2  = $signed({l1[37], l1[37:18]}) - $signed({l2[37], l2[37:18]});
reg  [2:0] t = 0;
wire signed [19:0] o = l2[37:18];
always @(posedge clk) begin
	t <= t + 1'd1;
	if (X == 4 ? ~t[0] : t == 0) begin                                           // 7.16 MHz
		dc <= dc + ac0;                                          // 2^-18: 4.3 Hz
		l1 <= l1 + (e1 <<< 10) + (e1 <<< 8);                    // 1/205: 5.6 kHz
		l2 <= l2 + (e2 <<< 10) + (e2 <<< 8);
	end
	audio <= o > 20'sd131071 ? 16'h7FFF : o < -20'sd131072 ? 16'h8000 : o[17:2];
end
endmodule
