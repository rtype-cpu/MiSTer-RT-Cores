// Simulation only: stands in for sdram.sv and the chip, with the same waiting times and no pins. Much faster.
module sdram (
	input clk, init, output reg ready,
	input pcm_req, input [19:0] pcm_addr, output reg [7:0] pcm_q, output reg pcm_ok,
	input gfx_req, input [15:0] gfx_addr, output reg gfx_ack, output reg [63:0] gfx_q, output reg gfx_ok,
	input wr_req, wr_pcm, input [19:0] wr_addr, input [7:0] wr_data, output reg wr_ack,
	inout [15:0] SDRAM_DQ, output [12:0] SDRAM_A, output [1:0] SDRAM_BA, output SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);
reg [63:0] g [0:65535]; reg [7:0] p [0:1048575];
reg [3:0] busy = 0, gt = 0, pt = 0; reg [8:0] rt = 0; reg [31:0] z = 32'h2545F491; reg [1:0] zd = 0; reg [6:0] zr = 0; reg rn = 0, pw = 0;
assign {SDRAM_A, SDRAM_BA, SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE} = '1;
always @(posedge clk) begin
`ifdef RLAT
	// the memory is busy at random: half of the turns a few clocks, now and then up to 120 clocks
	z <= {z[30:0], z[31] ^ z[21] ^ z[1] ^ z[0]};
	if (zr != 0) zr <= zr - 1'd1; else if (z[12:0] == 0) zr <= z[31:25]; else if (busy == 1) zr <= z[20] ? {4'd0, z[19:17]} : 7'd0;
`endif
	ready <= ~init; gfx_ack <= 0; gfx_ok <= 0; pcm_ok <= 0; wr_ack <= 0;
	if (wr_req & ~wr_ack) begin wr_ack <= 1; if (wr_pcm) p[wr_addr] <= wr_data; else g[wr_addr[18:3]][{wr_addr[2:0], 3'd0} +: 8] <= wr_data; end
	if (pcm_req) pw <= 1;
	rt <= rt == 359 ? 9'd0 : rt + 1'd1; if (rt == 359) rn <= 1;
	if (busy != 0) busy <= busy - 1'd1;
	if (gt != 0) begin gt <= gt - 1'd1; if (gt == 1) gfx_ok <= 1; end
	if (pt != 0) begin pt <= pt - 1'd1; if (pt == 1) begin pcm_ok <= 1; pcm_q <= p[pcm_addr]; end end
	if (busy == 0 && zr == 0) begin
		if (pw) begin pw <= 0; pt <= 5; busy <= 5; end
		else if (rn) begin rn <= 0; busy <= 5; end
		else if (gfx_req & ~gfx_ack) begin gfx_ack <= 1; gfx_q <= g[gfx_addr]; gt <= 8; busy <= 8; end
	end
end
endmodule
