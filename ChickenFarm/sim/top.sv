// The board and its memory. FAST: a plain memory on clk that answers after some
// clocks. Otherwise sdram.sv with a model of the chip that checks its timing.
module top
(
	input clk, clk_mem, clk_chip, reset, pause, long_line, flip, use_joy, no_tickets,
	input [3:0] h_adj, v_adj,
	input [15:0] in0, in1, dsw, input [31:0] joy,
	input init, output ready,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio, output [7:0] control
);
wire [15:0] c0, c1; wire notch, c_pause;
wire stopped /*verilator public_flat_rd*/;
controls controls (.clk(clk), .reset(reset), .stopped(stopped), .joy(joy), .dsw(dsw), .in0(c0), .in1(c1), .notch(notch), .pause(c_pause));
wire gfx_rd /*verilator public_flat_rd*/; wire cpu_rd, cpu_wr, snd_rd; wire [22:0] cpu_addr; wire [23:0] snd_addr; wire [18:0] gfx_addr; wire [15:0] cpu_d;
wire [15:0] cpu_q; wire cpu_ok, gfx_take, gfx_done, gfx_we, snd_ok; wire [4:0] gfx_wa; wire [15:0] gfx_wd; wire [7:0] snd_q;
board board (.*, .in0(use_joy ? c0 : in0), .in1(use_joy ? c1 : in1), .notch(use_joy & notch));

`ifdef FAST
reg [15:0] mem [0:4718591] /*verilator public_flat_rw*/;
assign ready = 1;
reg busy /*verilator public_flat_rw*/ = 0; reg [2:0] cw = 0; reg cok = 0; reg [15:0] cq;
reg [4:0] gc = 0; reg tk = 0, dn = 0, we = 0; reg [4:0] wa = 0; reg [15:0] wd; reg [18:0] ga;
reg [4:0] sc = 0; reg sok = 0;
assign cpu_ok = cok; assign cpu_q = cq; assign gfx_take = tk; assign gfx_done = dn; assign gfx_we = we; assign gfx_wa = wa - 5'd1; assign gfx_wd = wd;
assign snd_ok = sok; assign snd_q = snd_addr[0] ? mem[snd_addr[23:1]][15:8] : mem[snd_addr[23:1]][7:0];
always @(posedge clk) begin
	cok <= 0; tk <= 0; dn <= 0; we <= 0; sok <= 0;
	if ((cpu_rd | cpu_wr) & ~cok & ~busy) begin cw <= cw + 1'd1; if (cw == 4) begin cw <= 0; cok <= 1; if (cpu_wr) mem[cpu_addr] <= cpu_d; else cq <= mem[cpu_addr]; end end
	if (gc == 0) begin if (gfx_rd & ~tk) begin gc <= 1; tk <= 1; ga <= gfx_addr; end end
	else begin
		gc <= gc + 1'd1;
		if (gc <= 8) begin we <= 1; wa <= wa + 1'd1; wd <= mem[{1'b0, ga, 3'(gc - 5'd1)}]; end
		if (gc == 9) begin dn <= 1; gc <= 0; end
	end
	if (snd_rd & ~sok & ~busy) begin sc <= sc + 1'd1; if (sc == 7) begin sc <= 0; sok <= 1; end end
	if (reset) begin gc <= 0; wa <= 0; cw <= 0; end
end
`else
wire [15:0] DQ; wire [12:0] A; wire [1:0] BA; wire DQML, DQMH, nCS, nRAS, nCAS, nWE, CKE;
sdram sdram (.clk(clk), .clk_mem(clk_mem), .init(init), .ready(ready),
	.cpu_rd(cpu_rd), .cpu_wr(cpu_wr), .cpu_addr(cpu_addr), .cpu_d(cpu_d), .cpu_q(cpu_q), .cpu_ok(cpu_ok),
	.snd_rd(snd_rd), .snd_addr(snd_addr), .snd_q(snd_q), .snd_ok(snd_ok),
	.gfx_rd(gfx_rd), .gfx_addr(gfx_addr), .gfx_take(gfx_take), .gfx_done(gfx_done), .gfx_we(gfx_we), .gfx_wa(gfx_wa), .gfx_wd(gfx_wd), .gfx_reset(reset),
	.ld_wr(1'b0), .ld_addr(23'd0), .ld_d(16'd0), .ld_ok(),
	.SDRAM_DQ(DQ), .SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
chip chip (.clk(clk_chip), .DQ(DQ), .A(A), .BA(BA), .cmd({nRAS, nCAS, nWE}));
`endif
endmodule

`ifndef FAST
module chip (input clk, inout [15:0] DQ, input [12:0] A, input [1:0] BA, input [2:0] cmd);
reg [15:0] mem [0:8388607] /*verilator public_flat_rw*/;      // banks 0 and 1
reg [3:0] open = 0; reg [12:0] row [0:3]; longint t = 0, act [0:3], pre [0:3], rf = -100, last_rf = 0; integer bad = 0;
reg [15:0] q1, q2, q3; reg v1 = 0, v2 = 0, v3 = 0;      // q3: the way through the pins takes the data past one more edge of clk_mem
wire [22:0] w = {BA[0], row[BA], A[8:0]};
assign DQ = v3 ? q3 : 16'hZZZZ;
task err(input string s); bad = bad + 1; if (bad < 20) $display("sdram chip: %s at %0d", s, t); endtask
initial for (int i = 0; i < 4; i++) begin act[i] = -100; pre[i] = -100; end
always @(posedge clk) begin
	t <= t + 1; v1 <= 0; v2 <= v1; q2 <= q1; v3 <= v2; q3 <= q2;
	case (cmd)
	3'b011: begin if (open[BA]) err("row already open"); if (t - pre[BA] < 2) err("tRP"); if (t - act[BA] < 6) err("tRC"); if (t - rf < 6) err("tRFC"); open[BA] <= 1; row[BA] <= A; act[BA] <= t; end
	3'b101, 3'b100: begin
		if (!open[BA]) err("row not open"); if (t - act[BA] < 2) err("tRCD");
		if (cmd[0]) begin v1 <= 1; q1 <= mem[w]; if (A[10]) begin open[BA] <= 0; pre[BA] <= t + 1; if (t + 1 - act[BA] < 4) err("tRAS"); end end
		else begin mem[w] <= DQ; if (A[10]) begin open[BA] <= 0; pre[BA] <= t + 3; end end end
	3'b001: begin if (open != 0) err("refresh with open row"); for (int i = 0; i < 4; i++) if (t - pre[i] < 2) err("tRP before refresh"); if (t - last_rf > 760 && last_rf != 0) err("refresh late"); rf <= t; last_rf <= t; end
	3'b010: open <= 0;
	default: ;
	endcase
end
endmodule
`endif
