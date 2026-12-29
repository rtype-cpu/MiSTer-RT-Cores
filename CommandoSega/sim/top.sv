// Board and controls together, as in the MiSTer core. T80pa is clocked only
// where it can change: every input is sampled as at the real clock edge.
module top
(
	input clk, reset, pause, as_mame, turn, rom_wr, use_joy,
	input [7:0] p1, p2, d1, d2, input [10:0] joy, joy1, input [3:0] h_adj, v_adj,
	input [15:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [7:0] prom_q, output [15:0] audio
);
wire [7:0] c1, c2, c3, c4;
wire tick;
controls controls (.clk(clk), .reset(reset), .tick(tick), .joy1(joy), .joy2(joy1), .dsw1(d1), .dsw2(d2), .in_p1(c1), .in_p2(c2), .in_dsw1(c3), .in_dsw2(c4), .pause());
commsega_board #(.DOT(`SIM_DOT)) board (.*, .in_p1(use_joy ? c1 : p1), .in_p2(use_joy ? c2 : p2), .in_dsw1(use_joy ? c3 : d1), .in_dsw2(use_joy ? c4 : d2));
endmodule

module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
reg en = 0, ent = 0, rst = 0, p, n, i, m, w; reg [7:0] d;
always @(negedge CLK) begin
	en <= CEN_p | CEN_n | ~RESET_n; ent <= CEN_p | ~RESET_n;
	if (CEN_p | CEN_n | ~RESET_n) begin rst <= RESET_n; p <= CEN_p; n <= CEN_n; i <= INT_n; m <= NMI_n; w <= WAIT_n; d <= DI; end
end
wire g = CLK & en, gt = CLK & ent;
T80pa_core u (.CLK_T(gt), .RESET_n(rst), .CLK(g), .CEN_p(p), .CEN_n(n), .WAIT_n(w), .INT_n(i), .NMI_n(m), .BUSRQ_n(1'b1),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(A), .DI(d), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule

// Sound chips: clocked on their own clock enable and in the two clocks after a change.
module ay8910 (input clk, ce, reset, wr_addr, wr_data, input [7:0] din, output [7:0] dout, input [7:0] port_a, port_b, output [3:0] lev_a, lev_b, lev_c);
reg en = 0, c, r, wa, wd; reg [7:0] d; reg [1:0] more = 0;
wire act = ce | reset | wr_addr | wr_data;
always @(negedge clk) begin
	en <= act | (more != 0); more <= act ? 2'd2 : (more != 0) ? more - 1'd1 : 2'd0;
	c <= ce; r <= reset; wa <= wr_addr; wd <= wr_data; d <= din;
end
wire g = clk & en;
ay8910_core u (.clk(g), .ce(c), .reset(r), .wr_addr(wa), .wr_data(wd), .din(d), .*);
endmodule
