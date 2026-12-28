// Konami GX479: the whole board without the SDRAM chip
module board(
	input             clk,            // 48 MHz
	input             clk_ram,        // 96 MHz
	input             ram_init,
	input             reset,
	input             pause,
	input             echo_mame,

	// loader: 000000 program, 200000 samples, 300000 sound program, 320000 settings
	input             l_wr,
	input      [21:0] l_addr,
	input       [7:0] l_data,
	output            l_wait,
	input             nv_wr,          // saved settings
	input       [6:0] nv_a,
	input       [7:0] nv_d,
	output      [7:0] nv_q,
	output            nv_changed,

	// counters run freely; switches: coin or service, button, start; pressed = 1
	input      [11:0] tb1x, tb1y, tb2x, tb2y,
	input       [2:0] sw1, sw2,
	input             test,

	input             single, flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,
	output            ce_pix,
	output     [23:0] rgb, rgb_a, rgb_b,
	output            hblank, vblank, hsync, vsync, field,
	output signed [15:0] left, right,
	output            sample,

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE,

	output            dbg_ret, dbg_int, dbg_io, dbg_iowr, dbg_vb, dbg_page, dbg_swr, dbg_late, dbg_empty, dbg_sr, dbg_wempty,
	output      [9:0] dbg_srn,
	output     [31:0] dbg_srv,
	output     [31:0] dbg_pc, dbg_ioa, dbg_iod,
	output      [9:0] dbg_sa,
	output      [7:0] dbg_sd
);
wire ram_ready, vb_start;
reg  rst = 1;
always @(posedge clk) rst <= reset | ~ram_ready;

// a pause begins and ends at the start of the vertical blanking, so the program does not notice it
reg  pz = 0;
always @(posedge clk) if(rst) pz <= 0; else if(vb_start) pz <= pause;

// 25 MHz out of 48
reg [5:0] tacc = 0; reg tick = 0;
always @(posedge clk) begin tick <= 0; if(!pz) begin if(tacc >= 6'd23) begin tacc <= tacc - 6'd23; tick <= 1; end else tacc <= tacc + 6'd25; end if(rst) tacc <= 0; end

wire vb_level, page;
wire i_req, i_ack, c_req, c_ack, w_push, w_full, w_empty, v_req, v_ack, v_we, p_req, p_ack;
wire [21:5] i_addr, c_addr; wire [2:0] i_ra, c_ra; wire [31:0] i_q, c_q, w_data; wire [21:2] w_addr; wire [3:0] w_be;
wire [10:0] v_line; wire [8:0] v_wa, pal_a; wire [15:0] v_wd, pal_q; wire [19:0] p_addr; wire [7:0] p_q;
wire [7:0] out, snd_d, snd_q; wire snd_wr; wire [2:0] snd_a;
wire ee_do;

//---------------------------------------------------------------- ball counters: zero is where they stood at the last reset
reg [11:0] s1x, s1y, s2x, s2y; reg [2:0] sw1r, sw2r; reg testr;
reg [11:0] b1x, b1y, b2x, b2y;
always @(posedge clk) begin
	if(~out[6]) begin s1x <= tb1x; s1y <= tb1y; s2x <= tb2x; s2y <= tb2y; end
	b1x <= tb1x - s1x; b1y <= tb1y - s1y; b2x <= tb2x - s2x; b2y <= tb2y - s2y;
	sw1r <= sw1; sw2r <= sw2; testr <= test;
end
wire [3:0] n1 = {|sw1r,sw1r}, n2 = {|sw2r,sw2r};

mainboard main(
	.clk, .reset(rst), .tick, .vblank_start(vb_start & ~pz), .page,
	.i_req, .i_addr, .i_ack, .i_ra, .i_q, .c_req, .c_addr, .c_ack, .c_ra, .c_q,
	.w_push, .w_addr, .w_data, .w_be, .w_full, .w_empty, .pal_a, .pal_q,
	.out, .in_sys({4'd0,~testr,1'b0,ee_do,1'b0}),
	.in_tb1x({n1,b1x}), .in_tb1y({n1,b1y}), .in_tb2x({n2,b2x}), .in_tb2y({n2,b2y}),
	.snd_wr, .snd_a, .snd_d, .snd_q,
	.dbg_ret, .dbg_pc, .dbg_int, .dbg_empty, .dbg_sr, .dbg_srn, .dbg_srv, .dbg_io, .dbg_iowr, .dbg_ioa, .dbg_iod
);
assign dbg_vb = vb_start; assign dbg_page = page; assign dbg_wempty = w_empty;

eeprom93c46 eeprom(
	.clk, .reset(rst), .cs(out[2]), .sk(~out[1]), .di(out[0]), .dout(ee_do),
	.l_wr(nv_wr | (l_wr & l_addr[21:7] == 15'h6400)), .l_a(nv_wr | ~l_wr ? nv_a : l_addr[6:0]), .l_d(nv_wr ? nv_d : l_data), .l_q(nv_q), .changed(nv_changed)
);

video video(
	.clk, .clk_ram, .reset(~ram_ready), .single, .flip, .h_adj, .v_adj, .shorter, .page(~page),
	.v_req, .v_line, .v_ack, .v_we, .v_wa, .v_wd, .pal_a, .pal_q,
	.ce_pix, .rgb, .rgb_a, .rgb_b, .hblank, .vblank, .hsync, .vsync, .field, .vb_level, .vb_start
);

sound sound(
	.clk, .reset(rst), .pause(pz), .cpu_run(out[7]),
	.rom_wr(l_wr && l_addr[21:17] == 5'b11000), .rom_a(l_addr[16:0]), .rom_d(l_data),
	.h_wr(snd_wr), .h_a(snd_a), .h_d(snd_d), .h_q(snd_q),
	.smp_req(p_req), .smp_a(p_addr), .smp_ack(p_ack), .smp_q(p_q), .echo_mame, .left, .right, .sample,
	.dbg_wr(dbg_swr), .dbg_a(dbg_sa), .dbg_d(dbg_sd), .dbg_late, .dbg_pc()
);

// program and samples go to the SDRAM
reg l_req = 0; reg [21:0] la; reg [7:0] ld; wire l_ack;
assign l_wait = l_req != l_ack || !ram_ready;
always @(posedge clk) begin
	if(l_wr && !(l_addr[21] & l_addr[20])) begin l_req <= ~l_req; la <= l_addr[21] ? {2'b11,l_addr[19:0]} : l_addr; ld <= l_data; end
	if(!ram_ready) l_req <= l_ack;
end
sdram sdram(
	.clk(clk_ram), .clk_sys(clk), .init(ram_init), .ready(ram_ready),
	.v_req, .v_line, .v_ack, .v_we, .v_wa, .v_wd, .p_req, .p_addr, .p_ack, .p_q,
	.i_req, .i_addr, .i_ack, .i_ra, .i_q, .c_req, .c_addr, .c_ack, .c_ra, .c_q,
	.w_push, .w_addr, .w_data, .w_be, .w_full, .w_empty, .l_req, .l_addr(la), .l_data(ld), .l_ack,
	.SDRAM_DQ, .SDRAM_A, .SDRAM_BA, .SDRAM_DQML, .SDRAM_DQMH, .SDRAM_nCS, .SDRAM_nRAS, .SDRAM_nCAS, .SDRAM_nWE, .SDRAM_CKE
);
endmodule
