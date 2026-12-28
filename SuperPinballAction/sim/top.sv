// Board, controls and an SDRAM together, as in the MiSTer core
module top
(
	input clk, steady, chip_ok, reset, pause, loading, mem_busy, rom_wr, use_joy, flip, shake_on,
	input [7:0] dsw1, dsw2, p1, p2, sys, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [20:0] rom_addr, input [7:0] rom_data, output rom_wait,
	output vbl_tick, stopped, ce_pix, hblank, vblank, hsync, vsync, odd, output [23:0] rgb, output [15:0] audio
);
wire [7:0] c0 /*verilator public_flat_rd*/, c1 /*verilator public_flat_rd*/, cs /*verilator public_flat_rd*/;
wire [12:0] A; wire [1:0] BA; wire [15:0] DQ; wire DQML, DQMH, nCS, nRAS, nCAS, nWE, CKE;
controls controls (.clk(clk), .tick(vbl_tick & ~stopped), .joy_0(joy_0), .joy_1(joy_1), .in0(c0), .in1(c1), .in_sys(cs), .pause());
spbactn_board board (.*, .in0(use_joy ? c0 : p1), .in1(use_joy ? c1 : p2), .in_sys(use_joy ? cs : sys),
	.SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
sdram_chip chip (.clk(clk), .ok(chip_ok), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .cmd({nCS, nRAS, nCAS, nWE}));
endmodule

// The memory gets the inverted clock. Counts broken rules in bad. As the real one:
// - no command counts while the clock is not steady (ok = 0)
// - until its mode is set it keeps the one of the core before: MiSTer's menu, single words
// - the lines hold the last word when nobody drives them
module sdram_chip (input clk, ok, input [12:0] A, input [1:0] BA, inout [15:0] DQ, input DQML, DQMH, input [3:0] cmd);
reg [15:0] mem[0:1048575];
reg open = 0, mode = 0; reg [12:0] row; integer t = 0, t_act = -99, t_ref = -99, t_pre = -99; reg [31:0] bad = 0, refs = 0;
reg [15:0] out = 0; reg oe = 0; reg [2:0] bl = 1; integer t_ok = 0; reg [2:0] left = 0; reg [9:0] col;
assign DQ = (cmd == 4'b0100) ? 16'hZZZZ : out;
wire [19:0] at = {row[10:0], col[8:2], col[1:0]};
always @(negedge clk) begin
	t <= t + 1; oe <= 0; if (!ok) t_ok <= t; if (cmd == 4'b0100) out <= DQ;
	if (left != 0) begin out <= mem[at]; oe <= 1; left <= left - 1'd1; col[1:0] <= col[1:0] + 1'd1; if (left == 1) t_pre <= t; end
	if (ok) case (cmd)
		4'b0011: begin if (open || !mode || t - t_ref < 4 || t - t_pre < 1 || t - t_act < 4) bad <= bad + 1; open <= 1; row <= A; t_act <= t; end
		4'b0101: begin if (!open || t - t_act < 1 || !A[10] || DQML || DQMH) bad <= bad + 1; open <= 0; col <= A[9:0]; left <= bl; end
		4'b0100: begin if (!open || t - t_act < 1 || !A[10] || A[12:11] != {DQMH, DQML}) bad <= bad + 1; open <= 0; t_pre <= t + 2;
			if (!DQML) mem[{row[10:0], A[8:0]}][7:0] <= DQ[7:0]; if (!DQMH) mem[{row[10:0], A[8:0]}][15:8] <= DQ[15:8]; end
		4'b0001: begin if (open || t - t_ref < 4 || t - t_pre < 1) bad <= bad + 1; t_ref <= t; refs <= refs + 1; end
		4'b0010: if (t - t_ok < 9062) bad <= bad + 1; // 200 us of rest
		4'b0000: begin bl <= 3'd1 << A[1:0]; if (A != 13'h222) bad <= bad + 1; mode <= 1; end
		default: ;
	endcase
end
endmodule
