// Board and controls together, as in the MiSTer core. The picture ROM is a
// plain memory that answers like the SDRAM, sometimes late as with a refresh.
module top
(
	input clk, ck_cpu, ck_snd, output en_cpu, en_snd, input reset, pause, rom_wr, use_joy, as_mame,
	input [7:0] dsw, p0, p1, p2, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [19:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio, output [1:0] lockout,
	output [15:0] d_a, output [7:0] d_dout, d_ctrl, output d_wr, d_vbl_tick, d_irq_tick, d_top_tick, d_m1, d_line_end, d_busy, d_sbusy, output [7:0] d_in0
);
assign en_cpu = board.ce_p | board.ce_n | reset, en_snd = board.ym2203.en;
assign d_m1 = ~board.m1_n & ~board.mreq_n;
assign d_a = board.a, d_dout = board.dout, d_wr = board.mem_wr, d_vbl_tick = board.vbl_tick, d_irq_tick = board.irq_tick, d_top_tick = board.top_tick, d_ctrl = board.ctrl;
assign d_line_end = board.line_end, d_busy = board.video.ts != 0, d_sbusy = (board.video.ss != 0 || board.video.d_full || board.video.w_on) && board.v >= 15 && board.v < 239;
wire [7:0] c0, c1, c2; wire ce_cpu;
controls controls (.clk(clk), .ce(ce_cpu), .reset(reset), .joy_0(joy_0), .joy_1(joy_1), .lockout(lockout), .in0(c0), .in1(c1), .in2(c2), .pause());
assign d_in0 = c0;
wire gfx_rd; wire [16:0] gfx_addr; reg [31:0] gfx_q; reg gfx_ok = 0;
gemcrush_board board (.*, .pause_in(pause), .in0(use_joy ? c0 : p0), .in1(use_joy ? c1 : p1), .in2(use_joy ? c2 : p2));
reg [31:0] g[0:131071];
wire [19:0] ga = rom_addr - 20'h40000;
reg [3:0] w = 0; reg [8:0] rf = 0;
always @(posedge clk) begin
	if (rom_wr && rom_addr >= 20'h40000) g[ga[18:2]][8*ga[1:0] +: 8] <= rom_data;
	gfx_ok <= 0; rf <= (rf == 359) ? 9'd0 : rf + 1'd1;
	if (gfx_rd & ~gfx_ok) begin
		if (w == 0) w <= (rf < 7) ? 4'd11 : 4'd6;
		else w <= w - 1'd1;
		if (w == 1) begin gfx_ok <= 1; gfx_q <= g[gfx_addr]; end
	end
end
endmodule
