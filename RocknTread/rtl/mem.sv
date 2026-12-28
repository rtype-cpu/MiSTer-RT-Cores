// Graphics and program ROM in SDRAM, 8 bytes a read.
//
//   byte address   contents
//   000000-0fffff  68000 program, even byte first
//   100000-1fffff  text tiles
//   200000-3fffff  background tiles
//   400000-5fffff  rotation layer tiles
//   600000-9fffff  sprites
//
// Everything here runs on clk (48 MHz) except the SDRAM controller, which
// runs on clk2x, from the same PLL. Requests cross as toggles and stay still
// until they are answered.
module mem (
	input  logic         clk,
	input  logic         clk2x,
	input  logic         init,           // high until the PLL has locked

	// download, 16 bits at a time, low byte first
	input  logic         dl_we,
	input  logic [23:0]  dl_addr,
	input  logic [15:0]  dl_data,
	output logic         dl_busy,

	input  logic         prg_req, input logic [16:0] prg_ra, output logic prg_ok, output logic [63:0] prg_rd,
	input  logic         fg_req,  input logic [16:0] fg_ra,  output logic fg_ok,
	input  logic         bg_req,  input logic [17:0] bg_ra,  output logic bg_ok,
	input  logic         ro_req,  input logic [17:0] ro_ra,  output logic ro_ok,
	output logic [63:0]  tile_rd,
	input  logic         sp_req,  input logic [18:0] sp_ra,  output logic sp_ok,  output logic [63:0] sp_rd,

	inout  wire  [15:0]  SDRAM_DQ,
	output logic [12:0]  SDRAM_A,
	output logic         SDRAM_DQML, SDRAM_DQMH,
	output logic [1:0]   SDRAM_BA,
	output logic         SDRAM_nCS, SDRAM_nWE, SDRAM_nRAS, SDRAM_nCAS, SDRAM_CKE
);
	logic        t0 = 0, t1 = 0, t2 = 0;       // request toggles
	wire         k0, k1, k2;                   // answers
	wire  [63:0] q0, q1, q2;
	logic [25:1] a0, a1, a2;
	logic        w1;
	logic [15:0] d1;

	// port 0: text, background, rotation
	logic [2:0] who; wire busy0 = |who;
	always_ff @(posedge clk) begin
		{fg_ok, bg_ok, ro_ok} <= 0;
		if (busy0) begin
			if (k0 == t0) begin tile_rd <= q0; {fg_ok, bg_ok, ro_ok} <= who; who <= 0; end
		end else if (!(fg_ok | bg_ok | ro_ok)) begin
			if (fg_req)      begin who <= 3'b100; a0 <= {6'b000001, fg_ra, 2'd0}; t0 <= ~t0; end
			else if (bg_req) begin who <= 3'b010; a0 <= {5'b00001,  bg_ra, 2'd0}; t0 <= ~t0; end
			else if (ro_req) begin who <= 3'b001; a0 <= {5'b00010,  ro_ra, 2'd0}; t0 <= ~t0; end
		end
		if (init) who <= 0;
	end

	// port 1: program, and the download
	logic busy1;
	assign dl_busy = busy1 && w1;
	always_ff @(posedge clk) begin
		prg_ok <= 0;
		if (busy1) begin
			if (k1 == t1) begin busy1 <= 0; if (!w1) begin prg_rd <= q1; prg_ok <= 1; end end
		end else if (dl_we) begin
			busy1 <= 1; w1 <= 1; a1 <= {2'b00, dl_addr[23:1]}; d1 <= dl_data; t1 <= ~t1;
		end else if (prg_req && !prg_ok) begin
			busy1 <= 1; w1 <= 0; a1 <= {6'b000000, prg_ra, 2'd0}; t1 <= ~t1;
		end
		if (init) busy1 <= 0;
	end

	// port 2: sprites
	logic busy2;
	always_ff @(posedge clk) begin
		sp_ok <= 0;
		if (busy2) begin
			if (k2 == t2) begin busy2 <= 0; sp_rd <= q2; sp_ok <= 1; end
		end else if (sp_req && !sp_ok) begin
			busy2 <= 1; a2 <= {4'b0000, sp_ra, 2'd0} + 25'h0300000; t2 <= ~t2;
		end
		if (init) busy2 <= 0;
	end

	sdram u_sdram (
		.SDRAM_DQ, .SDRAM_A, .SDRAM_DQML, .SDRAM_DQMH, .SDRAM_BA, .SDRAM_nCS, .SDRAM_nWE, .SDRAM_nRAS, .SDRAM_nCAS,
		.SDRAM_CLK(), .SDRAM_CKE,
		.init, .clk(clk2x),
		.addr0(a0), .wrl0(1'b0), .wrh0(1'b0), .din0(16'd0), .dout0(q0), .req0(t0), .ack0(k0),
		.addr1(a1), .wrl1(w1),   .wrh1(w1),   .din1(d1),    .dout1(q1), .req1(t1), .ack1(k1),
		.addr2(a2), .wrl2(1'b0), .wrh2(1'b0), .din2(16'd0), .dout2(q2), .req2(t2), .ack2(k2));
endmodule
