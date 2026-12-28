// Every word that comes from the SDRAM, against the ROM files: what the 68000 takes, and what the tile and sprite sides get.
// tb_full fills rom (CHECK=1) and prints the counts.
module check (
	input logic clk, t_rd, input logic [23:0] t_a, input logic [15:0] t_q,
	input logic fg_ok, bg_ok, ro_ok, sp_ok, prg_ok, input logic [16:0] fg_ra, prg_ra, input logic [17:0] bg_ra, ro_ra, input logic [18:0] sp_ra,
	input logic [63:0] tile_rd, sp_rd, prg_rd
);
	logic [15:0] rom [0:5242879];
	int unsigned n [0:3], bad [0:3];           // 68000 words; then 8-byte groups: cache fills, tiles, sprites
	function automatic logic [63:0] g(input logic [23:0] b); g = {rom[23'(b[23:1]) | 23'd3], rom[23'(b[23:1]) | 23'd2], rom[23'(b[23:1]) | 23'd1], rom[23'(b[23:1])]}; endfunction
	initial for (int i = 0; i < 4; i++) begin n[i] = 0; bad[i] = 0; end
	task automatic see(input int k, input logic wrong, input logic [23:0] a, input logic [63:0] q);
		n[k] <= n[k] + 1; if (wrong) begin bad[k] <= bad[k] + 1; if (bad[k] < 10) $display("WRONG kind %0d address %h got %h", k, a, q); end
	endtask
	function automatic logic [15:0] be(input logic [18:0] i); be = {rom[23'(i)][7:0], rom[23'(i)][15:8]}; endfunction
	wire [23:0] ta = fg_ok ? {4'h1, fg_ra, 3'd0} : bg_ok ? 24'h200000 + {3'd0, bg_ra, 3'd0} : 24'h400000 + {3'd0, ro_ra, 3'd0};
	wire [23:0] sa = 24'h600000 + {2'd0, sp_ra, 3'd0};
	always_ff @(posedge clk) begin
		if (t_rd && t_a[23:20] == 0) see(0, t_q != be(t_a[19:1]), t_a, 64'(t_q));
		if (prg_ok) see(1, prg_rd != g({4'd0, prg_ra, 3'd0}), {4'd0, prg_ra, 3'd0}, prg_rd);
		if (fg_ok || bg_ok || ro_ok) see(2, tile_rd != g(ta), ta, tile_rd);
		if (sp_ok) see(3, sp_rd != g(sa), sa, sp_rd);
	end
endmodule
