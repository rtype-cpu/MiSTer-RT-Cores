// the board with its memory controller and a memory chip that checks every rule of the data sheet (sdram_strict.sv). The ROMs are
// always loaded through the controller, as the core does it
module simtop #(parameter SOUND = 1, SDR = 1)
(
	input clk, init, reset, pause,
	input ld_wr, slow, input [20:0] ld_a, input [7:0] ld_d, output ld_busy, output sd_ready,
	input [15:0] in0, input ctl, input [31:0] joy, input [7:0] dsw,          // ctl: the buttons come from controls.sv
	 input ball_x, ball_y, ball_l, ball_d,
	input [13:0] nv_a, input [7:0] nv_d, input nv_we, output [7:0] nv_q,
	input progressive, flip, input [3:0] h_adj, v_adj, input [1:0] shorter,
	output ce_pix, output [7:0] r, g, b, output hblank, vblank, hsync, vsync, field, frame, line, output signed [15:0] audio,
	output dbg_as, dbg_rw, output [23:0] dbg_a, output [15:0] dbg_d, output [7:0] dbg_w, output dbg_snd, output [15:0] dbg_ctl,
	input [3:0] dly_rom, dly_snd, dly_spr,             // up to so many clocks more before an access starts, at random
	output reg [31:0] cw, cbad, sw_, sbad, pw, pbad, crst, crbad, output reg [7:0] snd_max, output [31:0] hist_o, input [4:0] hist_i,
	output reg dbg_lds, output running, output [9:0] dbg_v, dbg_h, output [1:0] dbg_cd,
	output reg [31:0] errors, output reg [31:0] snd_late, output reg [7:0] rom_max, output reg [15:0] spr_drop
);
wire rom_req, rom_ok, snd_req, spr_req, spr_ack, spr_we; wire [16:0] rom_addr; wire [15:0] rom_q, spr_q; wire [17:0] snd_addr; wire [7:0] snd_q; wire [14:0] spr_addr; wire [2:0] spr_n;
board #(SOUND) board(.clk(clk), .reset(reset), .pause(pause), .ld_wr(ld_wr), .ld_a(ld_a), .ld_d(ld_d),
	.rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok), .snd_req(snd_req), .snd_addr(snd_addr), .snd_q(snd_q),
	.spr_req(spr_req), .spr_addr(spr_addr), .spr_ack(spr_ack), .spr_we(spr_we), .spr_n(spr_n), .spr_q(spr_q),
	.in0(ctl ? in0_c : in0), .dsw(dsw), .ball_x(ball_x), .ball_y(ball_y), .ball_l(ball_l), .ball_d(ball_d),
	.nv_a(nv_a), .nv_d(nv_d), .nv_we(nv_we), .nv_q(nv_q), .nv_dirty(),
	.progressive(progressive), .flip(flip), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .dot(), .dot_h(), .dot_v(), .short_on(),
	.ce_pix(ce_pix), .r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .field(field), .frame(frame), .line(line), .audio(audio),
	.dbg_as(dbg_as), .dbg_rw(dbg_rw), .dbg_a(dbg_a), .dbg_d(dbg_d), .dbg_w(dbg_w), .dbg_snd(dbg_snd), .dbg_ctl(dbg_ctl));

always @(posedge clk) if (~board.asn) dbg_lds <= ~board.ldsn;
wire [15:0] in0_c; reg vb_o; always @(posedge clk) vb_o <= vblank;
controls controls(.clk(clk), .reset(reset), .field(vblank & ~vb_o), .line(line & board.running), .run(board.running), .joy0(joy), .joy1(0), .ana0(0), .ana1(0), .mouse(0), .stick_speed(0), .ball_speed(0), .test_menu(0), .in0(in0_c),
	.ball_x(), .ball_y(), .ball_l(), .ball_d(), .pause_btn());
assign running = board.run, dbg_v = board.video.v, dbg_h = board.video.h, dbg_cd = board.video.cd;

generate if (SDR) begin : sdr
reg wr_req = 0; reg [19:0] wr_addr; reg [7:0] wr_data; wire wr_ack; assign ld_busy = wr_req;
always @(posedge clk) begin if (wr_ack) wr_req <= 0; if (ld_wr && ld_a < 21'hE8000) begin wr_req <= 1; wr_addr <= ld_a[19:0]; wr_data <= ld_d; end end
wire [15:0] dq; wire [12:0] a; wire [1:0] ba; wire ql, qh, cs, ras, cas, we, cke;
// later starts, at random. The answer "ready" is held back as long, only the start moves
reg [31:0] lf = 32'h1357_9BDF; always @(posedge clk) lf <= {lf[30:0], lf[31] ^ lf[21] ^ lf[1] ^ lf[0]};
function [3:0] pick(input [7:0] r, input [3:0] mx); pick = 4'((12'(r) * (12'(mx) + 12'd1)) >> 8); endfunction
reg rp = 0, sp = 0, vp = 0; reg [3:0] rn, sn, vn; wire k_ok;
wire k_rom = dly_rom == 0 ? rom_req : rp & rn == 0, k_snd = dly_snd == 0 ? snd_req : sp & sn == 0, k_spr = spr_req & (dly_spr == 0 | (vp & vn == 0));
assign rom_ok = k_ok & ~rp;
always @(posedge clk) begin
	if (rom_req && dly_rom != 0) begin rp <= 1; rn <= pick(lf[7:0], dly_rom); end else if (rp) begin if (rn == 0) rp <= 0; else rn <= rn - 1; end
	if (snd_req && dly_snd != 0) begin sp <= 1; sn <= pick(lf[15:8], dly_snd - 4'd1); end else if (sp) begin if (sn == 0) sp <= 0; else sn <= sn - 1; end
	if (!spr_req || spr_ack) vp <= 0; else if (!vp) begin vp <= 1; vn <= pick(lf[23:16], dly_spr); end else if (vn != 0) vn <= vn - 1;
end
sdram s(.clk(clk), .init(init), .ready(sd_ready), .rom_req(k_rom), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(k_ok), .snd_req(k_snd), .snd_addr(snd_addr), .snd_q(snd_q),
	.spr_req(k_spr), .spr_addr(spr_addr), .spr_ack(spr_ack), .spr_q(spr_q), .spr_we(spr_we), .spr_n(spr_n),
	.wr_req(wr_req), .wr_addr(wr_addr), .wr_data(wr_data), .wr_ack(wr_ack), .SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(ql), .SDRAM_DQMH(qh),
	.SDRAM_nCS(cs), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE(cke));

sdram_strict #(.CLK_PS(25000), .REPORT(0)) chip(.clk(~clk), .A(a), .BA(ba), .DQ(dq), .DQML(ql), .DQMH(qh), .nCS(cs), .nRAS(ras), .nCAS(cas), .nWE(we), .CKE(cke));
initial errors = 0;                 // the chip counts broken rules itself and prints them at the end
// every word the 68000 takes from the program ROM and every byte the 6809 takes from its ROMs, against the ROM file.
// 68000: the last value it has latched in the cycle; 6809: what lies there when its cycle ends, and the clock before (it needs two)
reg [7:0] rf[0:1048575]; always @(posedge clk) if (ld_wr && !ld_a[20]) rf[ld_a[19:0]] <= ld_d;
`define DIO board.cpu.excUnit.dataIo
reg [16:0] la, lc; reg isr, isc, have, fl_o; reg [15:0] lv; wire cap = `DIO.xToIrc | `DIO.xToDbin;
wire [19:0] sx = 20'hC0000 + {2'd0, snd_addr}; reg [7:0] din_o;
always @(posedge clk) begin
	if (board.as) begin isr <= board.cs_rom & board.rwn; la <= rom_addr; end
	if (cap & board.phi2) begin lv <= board.cpu_di; have <= 1; lc <= la; isc <= isr; end
	else if (have & ~cap) begin have <= 0; if (isc && board.cpu_rst) begin crst <= crst + 1; if (lv != {rf[{2'd0, lc, 1'b0}], rf[{2'd0, lc, 1'b1}]}) crbad <= crbad + 1; end
		else if (isc) begin cw <= cw + 1; if (lv != {rf[{2'd0, lc, 1'b0}], rf[{2'd0, lc, 1'b1}]}) cbad <= cbad + 1; end end
	if (reset) have <= 0; if (init) begin cw <= 0; cbad <= 0; crst <= 0; crbad <= 0; pw <= 0; pbad <= 0; end
	// every word of a sprite row the picture takes, against the ROM
	if (spr_we & board.video.wait_q) begin pw <= pw + 1; if (spr_q != {rf[20'h40000 + {1'b0, spr_addr, spr_n, 1'b0}], rf[20'h40000 + {1'b0, spr_addr, spr_n, 1'b1}]}) pbad <= pbad + 1; end
end
if (SOUND) begin : chks
always @(posedge clk) begin
	din_o <= board.on.snd.din;
	if (board.on.snd.cen_e & board.on.snd.nres & board.on.snd.rnw & board.on.snd.a[15] & ~&board.on.snd.bank[1:0]) begin
		sw_ <= sw_ + 1; if (board.on.snd.din != rf[sx] || din_o != rf[sx]) sbad <= sbad + 1; end
	if (init) begin sw_ <= 0; sbad <= 0; end
end
end
reg [31:0] hist[0:31]; assign hist_o = hist[hist_i];
// how long the sound processor waits for its byte (13 clocks after the request at the latest), the longest program access, sprite rows too late
reg [7:0] sc, rc; reg [2:0] tg; reg rr; integer pend;
always @(posedge clk) begin
	if (snd_req) begin sc <= 1; end else if (sc != 0) begin sc <= sc + 1; if (s.tag2 == 2) begin sc <= 0; hist[sc] <= hist[sc] + 1; if (sc > snd_max) snd_max <= sc; if (sc > 13) snd_late <= snd_late + 1; end end
	if (rom_req) begin rc <= 1; end else if (rc != 0) begin rc <= rc + 1; if (s.tag2 == 1) begin rc <= 0; if (rc > rom_max) rom_max <= rc; end end
	if (board.video.eol && board.video.ce && (board.video.fr != board.video.fw || board.video.rq || board.video.wait_q || board.video.full || board.video.pc != 0)) spr_drop <= spr_drop + 1;
	if (init) begin snd_late <= 0; rom_max <= 0; spr_drop <= 0; snd_max <= 0; for (int i = 0; i < 32; i++) hist[i] <= 0; end
end
end else begin : fast
// fixed delays in place of the memory controller: quicker
assign ld_busy = 0; assign sd_ready = ~init; assign hist_o = 0;
reg [15:0] m[0:524287]; reg [4:0] rs, ss, ps; reg [15:0] rq, pq; reg [7:0] sq; reg rok, pack, pwe; reg [2:0] pn; reg [3:0] pc; reg [14:0] pa;
assign rom_ok = rok; assign rom_q = rq; assign snd_q = sq; assign spr_ack = pack; assign spr_q = pq; assign spr_we = pwe; assign spr_n = pn;
wire [15:0] sw = m[19'h60000 + {2'd0, snd_addr[17:1]}];
always @(posedge clk) begin
	if (ld_wr && ld_a < 21'hE8000) begin if (ld_a[0]) m[ld_a[19:1]][7:0] <= ld_d; else m[ld_a[19:1]][15:8] <= ld_d; end
	rs <= {rs[3:0], rom_req}; if (rom_req) rok <= 0; if (rs[1]) rok <= 1; if (rs[3]) rq <= m[{2'd0, rom_addr}];
	ss <= {ss[3:0], snd_req}; if (ss[4]) sq <= snd_addr[0] ? sw[7:0] : sw[15:8];
	pack <= 0; pwe <= 0;
	if (spr_req && !pack && pc == 0) begin pack <= 1; pa <= spr_addr; pc <= 9; end
	if (pc != 0) begin pc <= pc - 1; if (pc <= 8) begin pwe <= 1; pn <= 3'(8 - pc); pq <= m[19'h20000 + {1'b0, pa, 3'd0} + 19'(8 - pc)]; end end
	if (init) begin pc <= 0; errors <= 0; snd_late <= 0; rom_max <= 0; spr_drop <= 0; end
end
end endgenerate
endmodule
