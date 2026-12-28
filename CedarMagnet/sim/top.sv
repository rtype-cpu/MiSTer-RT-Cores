module top #(parameter EXTRA = 160, MAMECHECK = 0)
(
	input clk, clk_ram, reset, pause, dl_wr, input [20:0] dl_addr, input [7:0] dl_data, output dl_wait, ram_ready,
	input [7:0] t_p1, t_p2, input t_coin1, t_coin2, t_test, joy_on, one_stick, setup, input [15:0] joy_0, joy_1, input slow_video, input [1:0] shorter, input real_speed, turn, input [3:0] h_adj, v_adj,
	output ce_pix, hblank, vblank, hsync, vsync, output [11:0] rgb, output signed [15:0] audio, output saved,
	input nv_wr, input [12:0] nv_addr, input [7:0] nv_din, output [7:0] nv_q,
	output test_rd, vbl_tick, irq_tick, stopped
);
// joy_on: the inputs go through controls.sv
wire [7:0] c_p1, c_p2; wire c_c1, c_c2, c_t;
controls ctl (.clk(clk), .reset(reset), .hold(stopped), .one_stick(one_stick), .joy_0(joy_0), .joy_1(joy_1), .osd_test(1'b0), .osd_setup(setup), .test_rd(test_rd),
	.in_p1(c_p1), .in_p2(c_p2), .coin1(c_c1), .coin2(c_c2), .test(c_t), .pause());
wire [7:0] in_p1 = joy_on ? c_p1 : t_p1, in_p2 = joy_on ? c_p2 : t_p2;
wire coin1 = joy_on ? c_c1 : t_coin1, coin2 = joy_on ? c_c2 : t_coin2, test = joy_on ? c_t : t_test;
wire [15:0] dq; wire [12:0] sa; wire [1:0] ba; wire dl, dh, cs, ras, cas, we, cke;
cedarmagnet #(EXTRA, MAMECHECK) board (.*, .pll_locked(1'b1), 
	.SDRAM_DQ(dq), .SDRAM_A(sa), .SDRAM_BA(ba), .SDRAM_DQML(dl), .SDRAM_DQMH(dh), .SDRAM_nCS(cs), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE(cke));
assign vbl_tick = board.vbl_tick;
assign irq_tick = board.irq_tick;
`ifdef CHIP
sdram_chip chip (.clk(~clk_ram), .dq(dq), .a(sa), .ba(ba), .dqm({dh, dl}), .cs_n(cs), .ras_n(ras), .cas_n(cas), .we_n(we));
`endif
// watched for the log
wire        io_w = board.io_wr_stb;
wire [15:0] io_a = board.a;
wire  [7:0] io_d = board.dout;
wire        wn_w = board.mem_wr_stb & board.sel_win;
wire        sp_w = board.sprite.io_wr_stb;
wire [15:0] sp_a = board.sprite.a;
wire  [7:0] sp_d = board.sprite.dout;
wire        sn_w = board.sound.io_wr_stb;
wire [15:0] sn_a = board.sound.a;
wire  [7:0] sn_d = board.sound.dout;
wire        p0_w = board.plane0.io_wr_stb;
wire [15:0] p0_a = board.plane0.a;
wire  [7:0] p0_d = board.plane0.dout;
wire        p1_w = board.plane1.io_wr_stb;
wire [15:0] p1_a = board.plane1.a;
wire  [7:0] p1_d = board.plane1.dout;
wire        sp_wait = board.sprite.busy & board.sprite.blt_port;
wire        late = board.main_late | board.sp_late;
endmodule
