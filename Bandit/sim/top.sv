// Board, controls and an SDRAM together, as in the MiSTer core
module top
(
	input clk, reset, pause, loading, rom_wr, use_joy, mame,
	input [15:0] dsw, in_p, input [6:0] sys, input [11:0] tx0, ty0, tx1, ty1,
	input [15:0] joy_0, joy_1, input [15:0] ana_0, ana_1, input [8:0] spin_0, spin_1, input [24:0] mouse, input [7:0] opt, input [3:0] h_adj, v_adj,
	input [20:0] rom_addr, input [7:0] rom_data, output rom_wait,
	output vbl_tick, ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio
);
wire [15:0] c_p; wire [6:0] c_s; wire [11:0] cx0, cy0, cx1, cy1; wire game_tick, b0x, b0y, b1x, b1y; wire [1:0] coin_block;
wire [12:0] A; wire [1:0] BA; wire [15:0] DQ; wire DQML, DQMH, nCS, nRAS, nCAS, nWE, CKE;
controls controls (.clk(clk), .tick(game_tick), .wheel(~dsw[1]), .pedal(~dsw[0]), .joy_0(joy_0), .joy_1(joy_1), .ana_0(ana_0), .spin_0(spin_0), .mouse(mouse), .coin_block(coin_block),
	.clr({b1y, b1x, b0y, b0x}), .in_p(c_p), .in_sys(c_s), .tx0(cx0), .ty0(cy0), .tx1(cx1), .ty1(cy1), .pause());
bandit_board board (.*, .steady(1'b1), .in_p(use_joy ? c_p : in_p), .in_sys(use_joy ? c_s : sys), .tx0(use_joy ? cx0 : tx0), .ty0(use_joy ? cy0 : ty0), .tx1(use_joy ? cx1 : tx1), .ty1(use_joy ? cy1 : ty1),
	.ball0_x_clr(b0x), .ball0_y_clr(b0y), .ball1_x_clr(b1x), .ball1_y_clr(b1y),
	.SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
// the memory gets the inverted clock; it checks every rule of the data sheet
sdram_strict #(.CLK_PS(20833), .WORDS(2097152)) chip (.clk(~clk), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .nCS(nCS), .nRAS(nRAS), .nCAS(nCAS), .nWE(nWE), .CKE(CKE));
endmodule

