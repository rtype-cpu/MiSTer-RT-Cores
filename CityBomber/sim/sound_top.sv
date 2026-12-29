module sound_top (input clk, reset, latch_wr, irq_set, prg_wr, input [7:0] latch_d, prg_data, input [14:0] prg_addr, output [15:0] audio,
	output [15:0] a, output [7:0] d, output wr);
reg [7:0] rom[0:524287] /*verilator public_flat_rw*/; wire rq; wire [18:0] ra; reg [7:0] q; reg ok = 0;
always @(posedge clk) begin ok <= rq & ~ok; q <= rom[ra]; end
sound #(.ADD(1), .FULL(2)) s (.clk(clk), .reset(reset), .pause(1'b0), .latch_wr(latch_wr), .latch_d(latch_d), .irq_set(irq_set), .prg_wr(prg_wr), .prg_addr(prg_addr), .prg_data(prg_data),
	.rom_req(rq), .rom_addr(ra), .rom_q(q), .rom_ok(ok), .audio(audio));
assign a = s.a, d = s.dout, wr = s.wr1;
endmodule
