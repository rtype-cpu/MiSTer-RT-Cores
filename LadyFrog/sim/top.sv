// Board and controls together, as in the MiSTer core. The picture ROMs are a
// plain memory that answers like the SDRAM, sometimes late as with a refresh.
module top
(
	input clk, input [5:0] ck, input reset, pause, rom_wr, use_joy, spr_high, flip, as_mame,
	input [7:0] dsw1, dsw2, p1, sys, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [18:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	output [15:0] d_a, d_sa, output [7:0] d_dout, d_sdout, output d_mem_wr, d_s_wr, d_vbl_tick, d_irq_tick, d_m1, d_frame, output [5:0] d_en
);
assign d_en = {board.msm.en, board.psg.en, board.ce_p | board.ce_n, board.ce_p, board.ce_p | board.ce_n, board.ce_p};
assign d_m1 = ~board.m1_n & ~board.mreq_n;
assign d_a = board.a, d_sa = board.sa, d_dout = board.dout, d_sdout = board.sdout, d_mem_wr = board.mem_wr, d_s_wr = board.s_wr, d_vbl_tick = board.vbl_tick, d_irq_tick = board.irq_tick;
wire [7:0] c_p, c_sys;
wire frame; assign d_frame = frame;
controls controls (.clk(clk), .reset(reset), .frame(frame), .joy_0(joy_0), .joy_1(joy_1), .in_p(c_p), .in_sys(c_sys), .pause());
wire gfx_rd; wire [16:0] gfx_addr; reg [31:0] gfx_q; reg gfx_ok = 0;
ladyfrog_board board (.*, .in_p(use_joy ? c_p : p1), .in_sys(use_joy ? c_sys : sys));
reg [7:0] g0[0:98303], g1[0:98303], g2[0:98303], g3[0:98303];
wire [18:0] ga = rom_addr - 19'h18000;
reg [3:0] w = 0; reg [8:0] rf = 0;
always @(posedge clk) begin
	if (rom_wr && rom_addr >= 19'h18000) case (ga[1:0])
		0: g0[ga[18:2]] <= rom_data; 1: g1[ga[18:2]] <= rom_data; 2: g2[ga[18:2]] <= rom_data; 3: g3[ga[18:2]] <= rom_data;
	endcase
	gfx_ok <= 0; rf <= (rf == 359) ? 9'd0 : rf + 1'd1;
	if (gfx_rd & ~gfx_ok) begin
		if (w == 0) w <= (rf < 6) ? 4'd11 : 4'd5;
		else w <= w - 1'd1;
		if (w == 1) begin gfx_ok <= 1; gfx_q <= {g3[gfx_addr], g2[gfx_addr], g1[gfx_addr], g0[gfx_addr]}; end
	end
end
endmodule
