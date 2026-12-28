// Konami 054539: eight sample voices with echo, 48 kHz.
// One multiplier and one voice at a time; a sample has 1000 clocks.
module k054539(
	input             clk,            // 48 MHz
	input             reset,
	input             pause,

	input             cs,             // one clock per access
	input             we,
	input       [9:0] a,
	input       [7:0] d,
	output reg  [7:0] q,
	output            busy,           // answer not there yet

	output            irq,

	output reg        rom_req,        // toggles
	output reg [19:0] rom_a,
	input             rom_ack,
	input       [7:0] rom_q,

	input             echo_mame,      // echo distance as MAME has it
	output reg signed [15:0] left, right,
	output reg        sample,
	output reg        late            // simulation: a sample took too long
);

//---------------------------------------------------------------- registers: 000-0ff voices, 100-1ff start addresses waiting for key on, 200-2ff
wire [7:0] rq;                        // processor side
reg  [9:0] e_a; reg e_we; reg [7:0] e_d; wire [7:0] eq; // voice side
reg  [7:0] ctl = 0, active = 0, bank = 0;
reg [16:0] ptr;
reg  [7:0] keytake, keystop; reg pf_got = 0;
reg  [7:0] keyed;                     // voice takes its start address
wire       latch = ctl[0];
wire       is_pos = a[9:8] == 0 && a[4:0] >= 5'h0c && a[4:0] <= 5'h0e;
wire [9:0] wa = latch && is_pos ? {2'b01,a[7:0]} : a;
wire       wr = cs & we;
// port b writes the position back while the processor writes other registers
tdpram #(10,8) regs(.clk, .a_a(cs ? (we ? wa : a) : a), .a_we(wr), .a_d(d), .a_q(rq), .b_a(e_a), .b_we(e_we), .b_d(e_d), .b_q(eq));

//---------------------------------------------------------------- echo memory, 32 KB, also readable by the processor
reg [13:0] x_a; reg x_we; reg [15:0] x_d; wire [15:0] x_q;
wire [14:0] pa = {ptr[16],ptr[13:0]};
wire  [7:0] pe, po;
wire        pw = wr && a == 10'h22d && bank == 8'h80;
tdpram #(14,8) echo_l(.clk, .a_a(pa[14:1]), .a_we(pw & ~pa[0]), .a_d(d), .a_q(pe), .b_a(x_a), .b_we(x_we), .b_d(x_d[7:0]),  .b_q(x_q[7:0]));
tdpram #(14,8) echo_h(.clk, .a_a(pa[14:1]), .a_we(pw &  pa[0]), .a_d(d), .a_q(po), .b_a(x_a), .b_we(x_we), .b_d(x_d[15:8]), .b_q(x_q[15:8]));

//---------------------------------------------------------------- processor side
reg  [2:0] rd_t = 0;
reg        pf_v = 0, pf_run = 0;      // byte read ahead from the sample ROM
reg  [7:0] pf_q;
reg        r_pend = 0;
wire       rd_rom = r_pend && a == 10'h22d && ctl[4] && bank != 8'h80;
assign busy = r_pend;
wire       have = rd_t >= 3'd2 && (!rd_rom || pf_v);
reg [22:0] tacc = 0; reg tst = 0; reg trun = 0; reg [7:0] tdiv = 0;
wire [23:0] tn = {1'b0,tacc} + 24'd38 + {16'd0,tdiv};
assign irq = tst;
always @(posedge clk) begin
	keyed <= keyed & ~keytake;
	if(keystop != 0) active <= active & ~keystop;
	if(wr) case(a)
		10'h214: if(!ctl[7]) begin active <= (active & ~keystop) | d; if(latch) keyed <= (keyed & ~keytake) | d; end
		10'h215: if(!ctl[7]) active <= active & ~keystop & ~d;
		10'h227: begin tdiv <= d; tacc <= 0; tst <= 0; trun <= 1; end
		10'h22c: active <= d;
		10'h22e: begin bank <= d; ptr <= 0; pf_v <= 0; end
		10'h22d: begin ptr <= ptr + 1'd1; pf_v <= 0; end
		10'h22f: ctl <= d;
		default: ;
	endcase
	// timer: 7200/(38+n) samples per half period
	if(trun && !pause && !(wr && a == 10'h227)) begin
		if(tn >= 24'd7200000) begin tacc <= 23'(tn - 24'd7200000); if(ctl[5]) tst <= ~tst; end
		else tacc <= tn[22:0];
	end
	if(wr && a == 10'h22f && !d[5]) tst <= 0;
	// reads
	if(cs && !we) begin r_pend <= 1; rd_t <= 0; end
	else if(r_pend) begin
		if(!rd_t[2]) rd_t <= rd_t + 1'd1;
		if(have) begin
			r_pend <= 0;
			q <= a == 10'h22d ? (!ctl[4] ? 8'd0 : bank == 8'h80 ? (pa[0] ? po : pe) : pf_q) : a == 10'h22c ? active : rq;
			if(a == 10'h22d && ctl[4]) begin ptr <= ptr + 1'd1; pf_v <= 0; end
		end
	end
	if(pf_got) begin pf_q <= rom_q; pf_v <= 1; end
	if(reset) begin ctl <= 0; active <= 0; keyed <= 0; trun <= 0; tst <= 0; r_pend <= 0; bank <= 0; ptr <= 0; pf_v <= 0; end
end

//---------------------------------------------------------------- volume: 10^(-1.8 n/64)/4 and square root pan, 18 bits
reg [17:0] vt[256]; reg [17:0] pt[16];
initial begin $readmemh("rtl/k054539_vol.hex", vt); $readmemh("rtl/k054539_pan.hex", pt); end
reg  [7:0] vta; reg [17:0] vtq;
always @(posedge clk) vtq <= vt[vta];

//---------------------------------------------------------------- voices
reg  [9:0] sdiv = 0; reg due = 0;
reg  [2:0] ch; reg [4:0] s = 0; reg [3:0] n;
reg [12:0] epos = 0;
reg signed [15:0] val[8]; reg [15:0] frac[8]; reg [23:0] lpos[8];
reg signed [15:0] cv; reg signed [25:0] cf; reg [24:0] pos;
reg [23:0] dl, lp, st; reg [7:0] vol, evol, pan; reg [15:0] edl; reg [7:0] md, lpf;
reg signed [31:0] sl, sr;
wire signed [25:0] step = md[5] ? -$signed({2'b0,dl}) : $signed({2'b0,dl});
wire dpcm = md[3:2] == 2'd2, wide = md[3:2] == 2'd1;
reg  [7:0] b0; reg looped;
reg        rrun = 0, rwho; reg [19:0] ra_v; reg rq_v = 0; reg [7:0] rv_q; reg rv_got = 0;
reg signed [17:0] ma, mb; reg signed [35:0] mp;
always @(posedge clk) mp <= ma * mb;
wire [3:0] nib = pos[0] ? b0[7:4] : b0[3:0];
reg signed [16:0] dstep;
always_comb case(nib) 4'd0,4'd8: dstep=0; 4'd1: dstep=17'sd256; 4'd2: dstep=17'sd512; 4'd3: dstep=17'sd1024; 4'd4: dstep=17'sd2048; 4'd5: dstep=17'sd4096; 4'd6: dstep=17'sd8192; 4'd7: dstep=17'sd16384;
	4'd9: dstep=-17'sd16384; 4'd10: dstep=-17'sd8192; 4'd11: dstep=-17'sd4096; 4'd12: dstep=-17'sd2048; 4'd13: dstep=-17'sd1024; 4'd14: dstep=-17'sd512; default: dstep=-17'sd256; endcase
wire signed [17:0] dsum = cv + dstep;
wire signed [15:0] dsat = dsum > 18'sd32767 ? 16'sd32767 : dsum < -18'sd32768 ? -16'sd32768 : dsum[15:0];
wire [15:0] wv = {rv_q,b0};
wire [3:0] pn = pan >= 8'h81 && pan <= 8'h8f ? 4'(pan - 8'h81) : pan >= 8'h11 && pan <= 8'h1f ? 4'(pan - 8'h11) : 4'd7;
wire [8:0] bsum = {1'b0,vol} + {1'b0,evol};
wire [13:0] edist = {1'b0,edl[15:3]} + {1'b0,epos};
wire [12:0] eidx = echo_mame ? edist[12:0] + epos : edist[12:0];
reg [17:0] vsel, vsel2; reg kt; reg signed [35:0] ep; reg [19:0] pf_c;
localparam [4:0] IDLE=0, EC0=1, EC1=2, EC2=3, VC=4, RD=5, CHK=6, STEP=7, GET=8, GETW=9, HI=10, HIW=11, EVAL=12, M0=13, M1=14, M2=15, M3=16, M4=17, M5=18, M6=19, M7=20, M8=21, M9=22, W0=23, W1=24, W2=25, NXT=26, OUT=27;
function signed [15:0] sat(input signed [31:0] x); sat = x > 32'sd32767 ? 16'sd32767 : x < -32'sd32768 ? -16'sd32768 : x[15:0]; endfunction

always @(posedge clk) begin
	if(!pause) sdiv <= sdiv == 10'd999 ? 10'd0 : sdiv + 1'd1;
	late <= 0; sample <= 0;
	if(sdiv == 10'd999 && !pause) begin due <= 1; if(due) late <= 1; end
	e_we <= 0; x_we <= 0; keytake <= 0; keystop <= 0;
	rv_got <= 0; pf_got <= 0;

	// sample ROM: voices first, reading ahead for the processor in between
	if(!rrun) begin
		if(rq_v) begin rrun <= 1; rwho <= 0; rom_a <= ra_v; rom_req <= ~rom_req; rq_v <= 0; end
		else if(ctl[4] && bank != 8'h80 && !pf_v && !pf_got && !(wr && a[9:4] == 6'h22) && s == IDLE) begin rrun <= 1; rwho <= 1; pf_c <= {bank[2:0],ptr}; rom_a <= {bank[2:0],ptr}; rom_req <= ~rom_req; end
	end else if(rom_req == rom_ack) begin
		rrun <= 0; rv_q <= rom_q;
		if(!rwho) rv_got <= 1; else if(pf_c == {bank[2:0],ptr}) pf_got <= 1;
	end

	case(s)
	IDLE: if(due) begin due <= 0; ch <= 0; sl <= 0; sr <= 0; x_a <= {1'b0,epos}; if(ctl[0]) s <= EC0; else begin left <= 0; right <= 0; sample <= 1; end end

	EC0: s <= EC1;
	EC1: s <= EC2;
	EC2: begin sl <= {{8{x_q[15]}},x_q,8'd0}; sr <= {{8{x_q[15]}},x_q,8'd0}; x_we <= 1; x_d <= 0; s <= VC; end
	VC: if(active[ch]) begin s <= RD; n <= 0; e_a <= {2'b00,ch,5'd0}; end else s <= NXT;
	RD: begin
		// bytes 0-6, 7, 8-a, c-e, then 200+, two clocks behind
		n <= n + 1'd1;
		e_a <= n < 4'd10 ? {2'b00,ch,1'b0,n + 4'd1} : n == 4'd10 ? {1'b0,keyed[ch],ch,5'h0c} : n == 4'd11 ? {1'b0,kt,ch,5'h0d} : n == 4'd12 ? {1'b0,kt,ch,5'h0e} : {6'b100000,ch,n[0] ? 1'b0 : 1'b1};
		if(n == 4'd10) begin kt <= keyed[ch]; if(keyed[ch]) keytake[ch] <= 1; end
		case(n)
			4'd1: dl[7:0] <= eq; 4'd2: dl[15:8] <= eq; 4'd3: dl[23:16] <= eq; 4'd4: vol <= eq; 4'd5: evol <= eq; 4'd6: pan <= eq;
			4'd7: edl[7:0] <= eq; 4'd8: edl[15:8] <= eq; 4'd9: lp[7:0] <= eq; 4'd10: lp[15:8] <= eq; 4'd11: lp[23:16] <= eq;
			4'd12: st[7:0] <= eq; 4'd13: st[15:8] <= eq; 4'd14: st[23:16] <= eq; 4'd15: md <= eq;
			default: ;
		endcase
		if(n == 4'd15) s <= CHK;
	end
	CHK: begin
		lpf <= eq;
		if(st != lpos[ch]) begin cv <= 0; cf <= {10'd0,16'd0} + step; end
		else begin cv <= val[ch]; cf <= (dpcm ? $signed({10'd0,frac[ch][14:0],1'b0}) : $signed({10'd0,frac[ch]})) + step; end
		pos <= dpcm ? {st,(st == lpos[ch]) & frac[ch][15]} : {1'b0,st};
		s <= STEP; looped <= 0;
	end
	STEP: if(cf[25:16] != 0 && md[3:2] != 2'd3) begin
			cf <= md[5] ? cf + 26'sd65536 : cf - 26'sd65536;
			pos <= md[5] ? pos - (wide ? 25'd2 : 25'd1) : pos + (wide ? 25'd2 : 25'd1);
			looped <= 0; s <= GET;
		end else s <= M0;
	GET: begin rq_v <= 1; ra_v <= dpcm ? pos[20:1] : pos[19:0]; s <= GETW; end
	GETW: if(rv_got) begin b0 <= rv_q; s <= wide ? HI : EVAL; end
	HI: begin rq_v <= 1; ra_v <= pos[19:0] + 20'd1; s <= HIW; end
	HIW: if(rv_got) s <= EVAL;
	EVAL: begin
		if(dpcm ? b0 == 8'h88 : wide ? wv == 16'h8000 : b0 == 8'h80) begin
			if(lpf[0] && !looped) begin looped <= 1; pos <= dpcm ? {lp,1'b0} : {1'b0,lp}; s <= GET; end
			else begin keystop[ch] <= ~ctl[7]; cv <= 0; s <= M0; end
		end else begin cv <= dpcm ? dsat : wide ? wv : {b0,8'd0}; s <= STEP; end
	end
	// levels
	M0: begin vta <= vol; s <= M1; end
	M1: begin vta <= bsum[8] ? 8'd255 : bsum[7:0]; s <= M2; end
	M2: begin vsel <= vtq; s <= M3; end                                // volume
	M3: begin vsel2 <= vtq; ma <= {1'b0,vsel[17:1]}; mb <= {1'b0,pt[pn][17:1]}; s <= M4; end     // times left pan (pan is 17 bits, 1.0 = 20000)
	M4: begin mb <= {1'b0,pt[4'd14 - pn][17:1]}; s <= M5; end
	M5: begin ma <= mp[33:16]; mb <= {{2{cv[15]}},cv}; s <= M6; end
	M6: begin ma <= mp[33:16]; s <= M7; end
	M7: begin sl <= sl + 32'(mp >>> 11); ma <= {1'b0,vsel2[17:1]}; s <= M8; end
	M8: begin sr <= sr + 32'(mp >>> 11); x_a <= {1'b0,eidx}; s <= M9; end
	M9: begin ep <= mp; s <= W0; end
	W0: begin s <= W1; end
	W1: begin x_we <= 1; x_d <= x_q + ep[35:20] + {15'd0,ep[35] & (ep[19:0] != 0)}; val[ch] <= cv; lpos[ch] <= dpcm ? pos[24:1] : pos[23:0]; frac[ch] <= dpcm ? {pos[0],cf[15:1]} : cf[15:0]; n <= 0; s <= W2; end
	W2: begin
		if(!ctl[7]) begin e_we <= 1; e_a <= {2'b00,ch,5'h0c + {3'd0,n[1:0]}}; e_d <= n[1:0] == 0 ? lpos[ch][7:0] : n[1:0] == 2'd1 ? lpos[ch][15:8] : lpos[ch][23:16]; end
		n <= n + 1'd1; if(n == 4'd2) s <= NXT;
	end
	NXT: begin ch <= ch + 1'd1; s <= ch == 3'd7 ? OUT : VC; end
	OUT: begin left <= sat(sl >>> 8); right <= sat(sr >>> 8); sample <= 1; epos <= epos + 1'd1; s <= IDLE; end
	default: s <= IDLE;
	endcase
	if(reset) begin s <= IDLE; due <= 0; epos <= 0; rrun <= 0; rom_req <= rom_ack; rq_v <= 0; left <= 0; right <= 0; for(int i=0;i<8;i++) begin lpos[i] <= 0; val[i] <= 0; frac[i] <= 0; end end
end
endmodule
