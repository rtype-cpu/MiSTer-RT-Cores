// Main processor board: caches, work RAM, colour RAM, picture memory access, DMA, interrupts, registers
module mainboard(
	input             clk,            // 48 MHz
	input             reset,
	input             tick,           // 25 MHz

	input             vblank_start,   // one clock
	output reg        page,           // page the processor sees; the other one is shown

	// caches
	output reg        i_req,
	output reg [21:5] i_addr,
	input             i_ack,
	output      [2:0] i_ra,
	input      [31:0] i_q,
	output reg        c_req,
	output reg [21:5] c_addr,
	input             c_ack,
	output      [2:0] c_ra,
	input      [31:0] c_q,
	output            w_push,
	output     [21:2] w_addr,
	output     [31:0] w_data,
	output      [3:0] w_be,
	input             w_full,
	input             w_empty,

	// colours for the picture
	input       [8:0] pal_a,
	output reg [15:0] pal_q,

	// registers
	output reg  [7:0] out,            // 70000000
	input       [7:0] in_sys,
	input      [15:0] in_tb1x, in_tb1y, in_tb2x, in_tb2y,
	output reg        snd_wr,
	output      [2:0] snd_a,
	output      [7:0] snd_d,
	input       [7:0] snd_q,

	// for simulation
	output            dbg_ret,
	output     [31:0] dbg_pc,
	output            dbg_int,
	output            dbg_empty, dbg_sr,
	output      [9:0] dbg_srn,
	output     [31:0] dbg_srv,
	output            dbg_io, dbg_iowr,
	output     [31:0] dbg_ioa, dbg_iod
);

//---------------------------------------------------------------- processor
wire [20:2] if_addr, if_pc;
wire        if_en, if_hit;
wire [31:0] if_data;
wire        d_req, d_we, d_sx, d_adv, d_ready, d_hold;
wire [31:0] d_addr, d_wdata, d_rdata;
wire  [1:0] d_size;
wire  [7:0] dcr_num;
wire        dcr_rd, dcr_wr, dcr_ready;
wire [31:0] dcr_wdata;
reg  [31:0] dcr_rdata;
reg         irq;

ppc403 cpu(
	.clk, .reset, .tick, .irq,
	.if_addr, .if_en, .if_data, .if_hit, .if_pc,
	.d_req, .d_addr, .d_we, .d_size, .d_sx, .d_wdata, .d_adv, .d_ready, .d_rdata, .d_hold,
	.dcr_num, .dcr_rd, .dcr_wr, .dcr_wdata, .dcr_rdata, .dcr_ready,
	.dbg_ret, .dbg_pc, .dbg_int, .dbg_empty, .dbg_sr, .dbg_srn, .dbg_srv
);

//---------------------------------------------------------------- instruction cache, 8 KB, lines of 32 bytes
(* ramstyle = "no_rw_check" *) reg  [31:0] ic_d[2048];
(* ramstyle = "no_rw_check" *) reg   [8:0] ic_t[256];
reg  [31:0] ic_q;
reg   [8:0] ic_tq;
reg         i_fill = 0, i_wr = 0, i_re = 0, i_chk = 0;
reg   [2:0] i_n;
reg   [8:0] clr;                      // clears both tag memories after reset
wire        clearing = ~clr[8];
wire  [7:0] ic_twa = clearing ? clr[7:0] : i_addr[12:5];
always @(posedge clk) begin
	ic_q  <= ic_d[if_addr[12:2]];
	ic_tq <= ic_t[if_addr[12:5]];
`ifdef CLASH   // simulation: random data where a memory is read and written in the same clock
	if(i_wr && if_addr[12:2] == {i_addr[12:5],i_n}) ic_q <= $urandom;
	if((clearing || (i_wr && i_n == 3'd7)) && ic_twa == if_addr[12:5]) ic_tq <= 9'($urandom);
`endif
	if(i_wr) ic_d[{i_addr[12:5],i_n}] <= i_q;
	if(clearing || (i_wr && i_n == 3'd7)) ic_t[ic_twa] <= clearing ? 9'd0 : {1'b1,i_addr[20:13]};
end
assign if_data = ic_q;
`ifdef BREAK   // simulation: a cache without its guards that names its line too early, to try the check
always @(posedge clk) if(i_wr && i_n == 3'd0) ic_t[i_addr[12:5]] <= {1'b1,i_addr[20:13]};
assign if_hit  = ic_tq == {1'b1,if_pc[20:13]} && !clearing;
`else
assign if_hit  = ic_tq == {1'b1,if_pc[20:13]} && !i_fill && !i_re && !clearing;
`endif
assign i_ra    = i_n;
always @(posedge clk) begin
	i_re <= 0;
	if(!i_fill && !i_re && !clearing && !if_hit && i_chk) begin i_fill <= 1; i_req <= ~i_req; i_addr <= {1'b0,if_pc[20:5]}; end
	if(i_fill && !i_wr && i_req == i_ack) begin i_wr <= 1; i_n <= 0; end
	if(i_wr) begin i_n <= i_n + 1'd1; if(i_n == 3'd7) begin i_wr <= 0; i_fill <= 0; i_re <= 1; end end
	i_chk <= !reset;
	if(reset) begin i_fill <= 0; i_wr <= 0; i_req <= i_ack; end
end
always @(posedge clk) if(reset) clr <= 0; else if(clearing) clr <= clr + 1'd1;

//---------------------------------------------------------------- data side: processor or DMA
reg         m_dma = 0;                // DMA runs, the processor waits in mtdcr
reg         g_req, g_we;
reg  [31:0] g_addr;
wire        q_req  = m_dma ? g_req  : d_req;
wire [31:0] q_addr = m_dma ? g_addr : d_addr;
wire        q_we   = m_dma ? g_we   : d_we;
wire  [1:0] q_size = m_dma ? 2'd2   : d_size;
reg  [31:0] g_data;
wire [31:0] q_wd   = m_dma ? g_data : q_size == 2'd0 ? {4{d_wdata[7:0]}} : q_size == 2'd1 ? {2{d_wdata[15:0]}} : d_wdata;
wire  [3:0] q_be   = q_size == 2'd0 ? 4'b1000 >> q_addr[1:0] : q_size == 2'd1 ? (q_addr[1] ? 4'b0011 : 4'b1100) : 4'b1111;

wire is_ram = q_addr[30:17] == 14'h3f80;                  // 7f000000
wire is_pal = q_addr[30:14] == 17'h1fdc0;                 // 7f700000
wire is_rom = q_addr[30:23] == 8'hff;                     // 7f800000
wire is_vid = q_addr[30:19] == 12'h000;
wire is_io  = q_addr[30:28] == 3'd7 && q_addr[27:24] != 4'hf;
wire [21:2] q_pa = is_rom ? {1'b0,q_addr[20:2]} : {2'b10,page,q_addr[18:2]};

reg        m_v = 0, m_ram, m_pal, m_c, m_io, m_we, m_sx;
reg  [1:0] m_size, m_al;
reg [31:0] m_wd, m_addr;
reg  [3:0] m_be;
reg [21:2] m_pa;

wire take = q_req;                                        // launch, at this clock edge
reg [31:0] io_q;
wire done;                                                // access in the memory stage is complete

// work RAM 128 KB and colour RAM 16 KB
(* ramstyle = "no_rw_check" *) reg [7:0] ram0[32768] /*verilator public_flat_rd*/, ram1[32768] /*verilator public_flat_rd*/, ram2[32768] /*verilator public_flat_rd*/, ram3[32768] /*verilator public_flat_rd*/;
(* ramstyle = "no_rw_check" *) reg [7:0] pal0[4096] /*verilator public_flat_rd*/, pal1[4096] /*verilator public_flat_rd*/, pal2[4096] /*verilator public_flat_rd*/, pal3[4096] /*verilator public_flat_rd*/;
reg [31:0] ram_q, palr_q;
always @(posedge clk) begin
	if(take && is_ram && q_we) begin
		if(q_be[3]) ram0[q_addr[16:2]] <= q_wd[31:24];
		if(q_be[2]) ram1[q_addr[16:2]] <= q_wd[23:16];
		if(q_be[1]) ram2[q_addr[16:2]] <= q_wd[15:8];
		if(q_be[0]) ram3[q_addr[16:2]] <= q_wd[7:0];
	end
	if(take) ram_q <= {ram0[q_addr[16:2]],ram1[q_addr[16:2]],ram2[q_addr[16:2]],ram3[q_addr[16:2]]};
end
always @(posedge clk) begin
	if(take && is_pal && q_we) begin
		if(q_be[3]) pal0[q_addr[13:2]] <= q_wd[31:24];
		if(q_be[2]) pal1[q_addr[13:2]] <= q_wd[23:16];
		if(q_be[1]) pal2[q_addr[13:2]] <= q_wd[15:8];
		if(q_be[0]) pal3[q_addr[13:2]] <= q_wd[7:0];
	end
	if(take) palr_q <= {pal0[q_addr[13:2]],pal1[q_addr[13:2]],pal2[q_addr[13:2]],pal3[q_addr[13:2]]};
end
// copy of the 512 shown colours for the picture
(* ramstyle = "no_rw_check" *) reg [7:0] pv0[256], pv1[256], pv2[256], pv3[256];
// a colour written in the clock in which it is read goes past the memory
reg [31:0] pv_m, pv_f; reg [3:0] pv_h = 0; reg pv_lo;
wire       pv_we = take && is_pal && q_we && q_addr[13:10] == 0;
wire       pv_s  = pv_we && q_addr[9:2] == pal_a[8:1];
wire [31:0] pv_q = {pv_h[3] ? pv_f[31:24] : pv_m[31:24], pv_h[2] ? pv_f[23:16] : pv_m[23:16], pv_h[1] ? pv_f[15:8] : pv_m[15:8], pv_h[0] ? pv_f[7:0] : pv_m[7:0]};
always @(posedge clk) begin
	pv_h <= pv_s ? q_be : 4'd0; pv_f <= q_wd;
	if(pv_we) begin
		if(q_be[3]) pv0[q_addr[9:2]] <= q_wd[31:24];
		if(q_be[2]) pv1[q_addr[9:2]] <= q_wd[23:16];
		if(q_be[1]) pv2[q_addr[9:2]] <= q_wd[15:8];
		if(q_be[0]) pv3[q_addr[9:2]] <= q_wd[7:0];
	end
	pv_m <= {pv0[pal_a[8:1]],pv1[pal_a[8:1]],pv2[pal_a[8:1]],pv3[pal_a[8:1]]};
`ifdef CLASH
	if(pv_s) for(int k=0;k<4;k++) if(q_be[k]) pv_m[8*k+:8] <= 8'($urandom);
`endif
	pv_lo <= pal_a[0];
	pal_q <= pv_lo ? pv_q[15:0] : pv_q[31:16];
end

// data cache for program ROM and picture memory, 8 KB, written through
(* ramstyle = "no_rw_check" *) reg  [7:0] dc0[2048], dc1[2048], dc2[2048], dc3[2048];
(* ramstyle = "no_rw_check" *) reg  [9:0] dc_t[256];
reg [31:0] dc_q;
(* ramstyle = "no_rw_check" *) reg  [9:0] dc_tq;
wire        c_hit = dc_tq == {1'b1,m_pa[21:13]};
reg         c_wr = 0, c_wait = 0, c_run = 0, c_got = 0;
reg   [2:0] c_n;
reg  [31:0] c_word;
wire        st_upd = m_v && m_c && m_we && c_hit && !w_full;
wire [10:0] dc_wa  = c_wr ? {c_addr[12:5],c_n} : m_pa[12:2];
wire [31:0] dc_wd  = c_wr ? c_q : m_wd;
wire  [3:0] dc_we  = c_wr ? 4'hf : st_upd ? m_be : 4'h0;
wire  [7:0] dc_twa = clearing ? clr[7:0] : c_addr[12:5];
always @(posedge clk) begin
	if(take) begin
		dc_q  <= {dc0[q_pa[12:2]],dc1[q_pa[12:2]],dc2[q_pa[12:2]],dc3[q_pa[12:2]]};
		dc_tq <= dc_t[q_pa[12:5]];
	end
`ifdef CLASH
	if(take && dc_we != 0 && dc_wa == q_pa[12:2]) dc_q <= $urandom;
	if(take && (clearing || (c_wr && c_n == 3'd7)) && dc_twa == q_pa[12:5]) dc_tq <= 10'($urandom);
`endif
	if(dc_we[3]) dc0[dc_wa] <= dc_wd[31:24];
	if(dc_we[2]) dc1[dc_wa] <= dc_wd[23:16];
	if(dc_we[1]) dc2[dc_wa] <= dc_wd[15:8];
	if(dc_we[0]) dc3[dc_wa] <= dc_wd[7:0];
	if(clearing || (c_wr && c_n == 3'd7)) dc_t[dc_twa] <= clearing ? 10'd0 : {1'b1,c_addr[21:13]};
end
assign c_ra = c_n;
assign w_push = m_v && m_c && m_we && !w_full;
assign w_addr = m_pa; assign w_data = m_wd; assign w_be = m_be;
// a miss: wait until earlier writes are begun, then fetch the line
always @(posedge clk) begin
	if(m_v && m_c && !m_we && !c_hit && !c_run && !c_got) begin c_run <= 1; c_wait <= 1; end
	if(c_wait && w_empty) begin c_wait <= 0; c_req <= ~c_req; c_addr <= m_pa[21:5]; c_n <= 0; end
	if(c_run && !c_wait && !c_wr && c_req == c_ack && !c_got) c_wr <= 1;
	if(c_wr) begin
		c_n <= c_n + 1'd1;
		if(c_n == m_pa[4:2]) c_word <= c_q;
		if(c_n == 3'd7) begin c_wr <= 0; c_run <= 0; c_got <= 1; end
	end
	if(c_got) c_got <= 0;
	if(reset) begin c_run <= 0; c_wait <= 0; c_wr <= 0; c_got <= 0; c_req <= c_ack; end
end

// registers: answer after two clocks
reg [1:0] io_t = 0;
always @(posedge clk) begin
	if(m_v && m_io && io_t != 2'd2) io_t <= io_t + 1'd1; else io_t <= 0;
	if(reset) io_t <= 0;
end
wire io_w = m_v && m_io && m_we && io_t == 2'd0;
wire io_done = io_t == 2'd2;

assign done = !m_v || m_ram || m_pal || (m_c && (m_we ? !w_full : (c_hit && !c_run) || c_got)) || (m_io && io_done) || !(m_ram|m_pal|m_c|m_io);
assign d_ready = done;
always @(posedge clk) begin
	if(take) begin
		m_v <= 1; m_ram <= is_ram; m_pal <= is_pal; m_c <= is_rom ? !q_we : is_vid; m_io <= is_io; m_we <= q_we; m_sx <= d_sx & ~m_dma;
		m_size <= q_size; m_al <= q_addr[1:0]; m_wd <= q_wd; m_be <= q_be; m_pa <= q_pa; m_addr <= q_addr;
	end else if(done) m_v <= 0;
	if(reset) m_v <= 0;
end
wire [31:0] rw = m_ram ? ram_q : m_pal ? palr_q : m_c ? (c_got ? c_word : dc_q) : m_io ? io_q : 32'd0;
wire [15:0] rh = m_al[1] ? rw[15:0] : rw[31:16];
wire  [7:0] rb = m_al[0] ? rh[7:0] : rh[15:8];
assign d_rdata = m_size == 2'd2 ? rw : m_size == 2'd1 ? {{16{m_sx & rh[15]}},rh} : {24'd0,rb};
// a cached read may not start in the clock in which the word before it is written to the cache
assign d_hold = m_v && m_c && m_we;

//---------------------------------------------------------------- registers at 70000000
// The program asks bit 2 after it has changed the page and waits while it is 1. The page must follow at once:
// if it waited for the end of the picture, a help screen in the demo would flicker between the two pages.
assign snd_a = m_addr[2:0];
assign snd_d = m_wd[7:0];
wire [7:0] io_b = m_be[3] ? m_wd[31:24] : m_be[2] ? m_wd[23:16] : m_be[1] ? m_wd[15:8] : m_wd[7:0];
always @(posedge clk) begin
	snd_wr <= 0;
	if(io_w) begin
		if(m_addr[27:0] == 28'd0) begin out <= m_wd[31:24]; page <= m_wd[27]; end
		if(m_addr[27:4] == 24'h8) snd_wr <= 1;
	end
	case(m_addr[7:5])
		3'd0: io_q <= {in_sys[7:3],1'b0,in_sys[1:0],24'd0};
		3'd1: io_q <= m_addr[4:2] == 0 ? {in_tb1x,in_tb1y} : 32'd0;
		3'd2: io_q <= m_addr[4:2] == 0 ? {in_tb2x,in_tb2y} : 32'd0;
		3'd4: io_q <= m_addr[4] ? 32'd0 : {4{snd_q}};
		default: io_q <= 0;
	endcase
	if(m_addr[27:8] != 0) io_q <= 0;
	if(reset) begin out <= 0; page <= 0; end
end
reg irq1 = 0;
always @(posedge clk) begin
	if(vblank_start) irq1 <= 1;
	if(io_w && m_addr[27:2] == 26'h38) irq1 <= 0;
	if(reset) irq1 <= 0;
end

//---------------------------------------------------------------- device control registers and DMA
reg [31:0] exier, dmasr, dcr_cr[4], dcr_da[4], dcr_sa[4]; reg [15:0] dcr_ct[4]; reg [31:0] iocr;
reg  [1:0] ch;
reg  [2:0] gs = 0;                    // 0 idle 1 read 2 wait 3 write 4 wait
wire [3:0] dma_irq;
genvar i; generate for(i=0;i<4;i=i+1) begin : di assign dma_irq[i] = dcr_cr[i][30] & (dmasr[31-i] | dmasr[27-i]); end endgenerate
wire [31:0] exisr = {8'd0,dma_irq[0],dma_irq[1],dma_irq[2],dma_irq[3],16'd0,irq1,3'd0};
always @(posedge clk) irq <= |(exisr & exier);
reg dcr_r1;                          // one clock for the register read
assign dcr_ready = gs == 0 && !dcr_wr && !dcr_r1;
always @(posedge clk) begin
	dcr_r1 <= dcr_wr;
	case(dcr_num)
		8'h40: dcr_rdata <= exisr; 8'h42: dcr_rdata <= exier; 8'he0: dcr_rdata <= dmasr; 8'ha0: dcr_rdata <= iocr;
		default: if(dcr_num[7:5] == 3'b110) case(dcr_num[2:0])
			3'd0: dcr_rdata <= dcr_cr[dcr_num[4:3]]; 3'd1: dcr_rdata <= {16'd0,dcr_ct[dcr_num[4:3]]};
			3'd2: dcr_rdata <= dcr_da[dcr_num[4:3]]; 3'd3: dcr_rdata <= dcr_sa[dcr_num[4:3]]; default: dcr_rdata <= 0; endcase
			else dcr_rdata <= 0;
	endcase
	g_req <= 0;
	if(dcr_wr) case(dcr_num)
		8'h42: exier <= dcr_wdata; 8'he0: dmasr <= dmasr & ~(dcr_wdata & 32'hfff80070); 8'ha0: iocr <= dcr_wdata;
		default: if(dcr_num[7:5] == 3'b110) case(dcr_num[2:0])
			3'd0: begin dcr_cr[dcr_num[4:3]] <= dcr_wdata; if(dcr_wdata[31]) begin gs <= 1; ch <= dcr_num[4:3]; m_dma <= 1; end end
			3'd1: dcr_ct[dcr_num[4:3]] <= dcr_wdata[15:0];
			3'd2: dcr_da[dcr_num[4:3]] <= dcr_wdata;
			3'd3: dcr_sa[dcr_num[4:3]] <= dcr_wdata;
			default: ; endcase
	endcase
	case(gs)
		3'd1: if(!d_hold) begin g_req <= 1; g_we <= 0; g_addr <= {dcr_sa[ch][31:2],2'b00}; gs <= 2; end
		3'd2: if(!g_req && done) begin g_data <= d_rdata; g_req <= 1; g_we <= 1; g_addr <= {dcr_da[ch][31:2],2'b00}; gs <= 3; end
		3'd3: if(!g_req && done) begin
			if(dcr_cr[ch][24]) dcr_sa[ch] <= dcr_sa[ch] + 32'd4;
			if(dcr_cr[ch][25]) dcr_da[ch] <= dcr_da[ch] + 32'd4;
			dcr_ct[ch] <= dcr_ct[ch] - 1'd1;
			if(dcr_ct[ch] == 16'd1) begin gs <= 0; m_dma <= 0; dmasr[31-ch] <= 1; end else gs <= 1;
			end
		default: ;
	endcase
	if(reset) begin exier <= 0; dmasr <= 0; gs <= 0; m_dma <= 0; iocr <= 0; for(int k=0;k<4;k++) dcr_cr[k] <= 0; end
end

assign dbg_io = m_v && m_io && io_done; assign dbg_iowr = m_we; assign dbg_ioa = m_addr; assign dbg_iod = m_we ? m_wd : d_rdata;
endmodule
