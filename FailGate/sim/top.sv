// The game with its controls and the memory chip, as in the MiSTer core
module top
(
	input clk, reset, init, pause, use_joy, flip, rom_wr, input [20:0] rom_addr, input [7:0] rom_data, output rom_wait, ready, held,
	input [7:0] p1, p2, sys, coin, dsw1, dsw2, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	// for the test program
	output [15:0] g_a, s_a, output [7:0] g_dout, s_dout, g_v, g_ctrl, output g_wr, s_wr, g_line_end,
	input [7:0] dmax,          // reads of the memory chip start 0 to dmax clocks later, at random
	output o_ack, o_ok, output [18:0] o_addr, output [31:0] o_q,
	output [15:0] g_bg_x, g_bg_y, g_fg_x, g_fg_y
);
assign {g_a, g_dout, g_v, g_ctrl, g_wr, g_line_end} = {game.a, game.dout, game.v, game.ctrl, game.wr, game.line_end};
assign {s_a, s_dout, s_wr} = {game.sound.a, game.sound.dout, game.sound.wr};
assign g_bg_x = game.video.bg_x, g_bg_y = game.video.bg_y, g_fg_x = game.video.fg_x, g_fg_y = game.video.fg_y;
wire [7:0] c1, c2, cs, cc;
controls controls (.clk(clk), .reset(reset), .run(~held), .joy_0(joy_0), .joy_1(joy_1), .in_p1(c1), .in_p2(c2), .in_sys(cs), .in_coin(cc), .pause());
wire rd, rd_ack, rd_ok; wire [18:0] rd_addr; wire [31:0] rd_q;
failgate game (.*, .in_p1(use_joy ? c1 : p1), .in_p2(use_joy ? c2 : p2), .in_sys(use_joy ? cs : sys), .in_coin(use_joy ? cc : coin));
reg [31:0] lf = 32'h1234567; reg [7:0] dly = 0; reg rd_w = 0;
wire rd_late = rd & (dmax == 0 || (rd_w && dly == 0));
always @(posedge clk) begin
	lf <= {lf[30:0], lf[31] ^ lf[21] ^ lf[1] ^ lf[0]};
	if (!rd || rd_ack) rd_w <= 0;
	else if (!rd_w) begin rd_w <= 1; dly <= 8'(lf[15:0] % (dmax + 1)); end
	else if (dly != 0) dly <= dly - 1'd1;
end
assign {o_ack, o_ok, o_addr, o_q} = {rd_ack, rd_ok, rd_addr, rd_q};
wire [15:0] dq; wire [12:0] ra; wire [1:0] ba, dqm; wire ras_n, cas_n, we_n;
loader loader (.*, .rd(rd_late), .SDRAM_DQ(dq), .SDRAM_A(ra), .SDRAM_BA(ba), .SDRAM_DQML(dqm[0]), .SDRAM_DQMH(dqm[1]), .SDRAM_nCS(), .SDRAM_nRAS(ras_n), .SDRAM_nCAS(cas_n), .SDRAM_nWE(we_n), .SDRAM_CKE());
sdram_model chip (.clk(clk), .dq(dq), .a(ra), .ba(ba), .dqm(dqm), .ras_n(ras_n), .cas_n(cas_n), .we_n(we_n));
endmodule
