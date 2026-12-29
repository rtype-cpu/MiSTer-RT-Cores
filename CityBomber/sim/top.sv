// Board, controls and an SDRAM together, as in the MiSTer core
module top
(
	input clk, locked, nolock, reset,   // locked: the clock is good. nolock: the core is not told
	input pause, loading, rom_wr, use_joy, waits,
	input [7:0] dsw0, dsw1, in0, in1, in2, wheel, pedal,
	input [31:0] joy_0, joy_1, input [15:0] stick_0, stick_r, input [7:0] paddle, input [8:0] spin, input [1:0] speed, input [3:0] h_adj, v_adj,
	input [20:0] rom_addr, input [7:0] rom_data, output rom_wait,
	output vbl_tick, ce_pix, hblank, vblank, hsync, vsync, flipped, output [23:0] rgb, output [15:0] audio
);
wire [7:0] c0, c1, c2, cw, cp;
wire [12:0] A; wire [1:0] BA; wire [15:0] DQ; wire DQML, DQMH, nCS, nRAS, nCAS, nWE, CKE;
controls controls (.clk(clk), .tick(vbl_tick), .hold(pause), .joy_0(joy_0[15:0]), .joy_1(joy_1[15:0]), .stick_l(stick_0), .stick_r(stick_r), .paddle(paddle), .spin(spin), .speed(speed), .reverse(1'b0),
	.sw3(in0[7:5]), .sw4(in1[7]), .in0(c0), .in1(c1), .in2(c2), .wheel(cw), .pedal(cp), .pause());
citybomb_board board (.*, .locked(locked | nolock), .in0(use_joy ? c0 : in0), .in1(use_joy ? c1 : in1), .in2(use_joy ? c2 : in2), .wheel(use_joy ? cw : wheel), .pedal(use_joy ? cp : pedal),
	.SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
`ifdef STRICT
sdram_strict #(.CLK_PS(18084), .WORDS(2097152)) chip (.clk(~clk), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .nCS(nCS | ~locked), .nRAS(nRAS), .nCAS(nCAS), .nWE(nWE), .CKE(CKE));
`else
sdram_chip chip (.clk(clk), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .cmd({nCS | ~locked, nRAS, nCAS, nWE}));
`endif
endmodule

// The memory gets the inverted clock. Counts broken rules in bad (18 ns clock: row to
// column 2 clocks, activate to activate and refresh 4, precharge 2).
module sdram_chip (input clk, input [12:0] A, input [1:0] BA, inout [15:0] DQ, input DQML, DQMH, input [3:0] cmd);
reg [15:0] mem[0:2097151];
reg open = 0, mode = 0; reg [12:0] row; integer t = 0, t_act = -99, t_ref = -99, t_pre = -99; reg [31:0] bad = 0, refs = 0;
reg [15:0] out; reg oe = 0, rd = 0; reg [8:0] col;
assign DQ = oe ? out : 16'hZZZZ;
wire [20:0] at = {row[11:0], A[8:0]};
reg [20:0] rat;
always @(negedge clk) begin
	t <= t + 1; oe <= 0; rd <= 0;
	if (rd) begin out <= mem[rat]; oe <= 1; end
	case (cmd)
		4'b0011: begin if (open || !mode || t - t_ref < 4 || t - t_pre < 2 || t - t_act < 4 || BA != 0) bad <= bad + 1; open <= 1; row <= A; t_act <= t; end
		4'b0101: begin if (!open || t - t_act < 2 || !A[10] || DQML || DQMH) bad <= bad + 1; open <= 0; rat <= at; rd <= 1; t_pre <= t + 1; end
		4'b0100: begin if (!open || t - t_act < 2 || !A[10] || A[12:11] != {DQMH, DQML}) bad <= bad + 1; open <= 0; t_pre <= t + 1;
			if (!DQML) mem[at][7:0] <= DQ[7:0]; if (!DQMH) mem[at][15:8] <= DQ[15:8]; end
		4'b0001: begin if (open || t - t_ref < 4 || t - t_pre < 2) bad <= bad + 1; t_ref <= t; refs <= refs + 1; end
		4'b0000: begin if (A != 13'h220) bad <= bad + 1; mode <= 1; end
		default: ;
	endcase
end
endmodule
