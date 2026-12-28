// The game with its controls and the memory chip, as in the MiSTer core
module top
(
	input clk, reset, init, pause, use_joy, flip, rom_wr, input [19:0] rom_addr, input [7:0] rom_data, output rom_wait, ready,
	input [7:0] p1, p2, sys, coin, dsw1, dsw2, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	// for the test program
	output [19:0] g_a, output [15:0] s_a, g_dout, output [7:0] s_dout, g_v, output g_wr, g_rd, s_wr, s_iw, g_line_end, g_halt, output [1:0] g_be,
	output m_ack, m_ok, output [18:0] m_addr, output [31:0] m_q
);
wire rd, rd_ack, rd_ok; wire [18:0] rd_addr; wire [31:0] rd_q;
assign {m_ack, m_ok, m_addr, m_q} = {rd_ack, rd_ok, rd_addr, rd_q};
assign {g_a, g_dout, g_v, g_be, g_line_end} = {game.a, game.dout, game.v, game.be, game.line_end};
assign g_wr = game.mwr & game.cce & ~game.io, g_rd = game.mrd & game.cpu.t3 & game.cce;
assign {s_a, s_dout, s_wr, s_iw} = {game.sound.a, game.sound.dout, game.sound.mem_wr, game.sound.iw};
wire [7:0] c1, c2, cs, cc;
controls controls (.clk(clk), .reset(reset), .run(~halt), .joy_0(joy_0), .joy_1(joy_1), .in_p1(c1), .in_p2(c2), .in_sys(cs), .in_coin(cc), .pause());
wire halt; assign g_halt = halt;
panicr game (.*, .in_p1(use_joy ? c1 : p1), .in_p2(use_joy ? c2 : p2), .in_sys(use_joy ? cs : sys), .in_coin(use_joy ? cc : coin));
`ifdef SIM24
// No memory chip: the data come two clocks after the request
reg [15:0] mem [0:393215] /* verilator public_flat_rw */;
reg [31:0] q; reg k = 0, ok = 0; reg [18:0] ra;
always @(posedge clk) begin k <= rd & ~k; ra <= rd_addr; ok <= k; q <= {mem[{ra[18:1], 1'b1}], mem[{ra[18:1], 1'b0}]}; end
assign rd_ack = k, rd_q = q, rd_ok = ok, rom_wait = 0, ready = 1;
`else
wire [15:0] dq; wire [12:0] ra; wire [1:0] ba, dqm; wire ras_n, cas_n, we_n;
loader loader (.*, .SDRAM_DQ(dq), .SDRAM_A(ra), .SDRAM_BA(ba), .SDRAM_DQML(dqm[0]), .SDRAM_DQMH(dqm[1]), .SDRAM_nCS(), .SDRAM_nRAS(ras_n), .SDRAM_nCAS(cas_n), .SDRAM_nWE(we_n), .SDRAM_CKE());
sdram_model chip (.clk(clk), .dq(dq), .a(ra), .ba(ba), .dqm(dqm), .ras_n(ras_n), .cas_n(cas_n), .we_n(we_n));
`endif
endmodule
