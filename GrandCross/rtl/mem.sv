// All ROMs in SDRAM, 8 bytes a read.
//
//   byte address   contents
//   000000-1fffff  68000 program
//   200000-3fffff  background tiles
//   400000-5fffff  sprites
//   600000-7fffff  ES-8712 samples
//   800000-87ffff  M6295 samples
//   880000-89ffff  text tiles
//
// clk2x (100.2 MHz) runs the 68000 and the SDRAM, clk (50.1 MHz) the rest.
// Both come from one PLL. Requests cross as toggles and stay still until
// they are answered.
module mem (
	input  logic         clk,
	input  logic         clk2x,
	input  logic         init,           // high until the PLL has locked

	// download, 16 bits at a time, low byte first (clk)
	input  logic         dl_we,
	input  logic [23:0]  dl_addr,
	input  logic [15:0]  dl_data,
	output logic         dl_busy,

	// program (clk2x)
	input  logic         prg_req, input logic [17:0] prg_ra, output logic prg_ok, output logic [63:0] prg_rd,
	// video and sound (clk)
	input  logic         b0_req, b1_req, fg_req, b0_bank, b1_bank,
	input  logic [15:0]  b0_ra, b1_ra, input logic [13:0] fg_ra,
	output logic         b0_ok, b1_ok, fg_ok, output logic [63:0] tile_rd,
	input  logic         snd_req, input logic [18:0] snd_ra, output logic snd_ok,
	input  logic         sp_req, input logic [17:0] sp_ra, output logic sp_ok, output logic [63:0] sp_rd,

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
	logic        w0 = 0;
	logic [15:0] d0;

	// port 0: program, and the download
	logic busy0 = 0, dl_t = 0, dl_s = 0;
	logic [23:1] dl_a; logic [15:0] dl_d;
	always_ff @(posedge clk) if (dl_we) begin dl_t <= ~dl_t; dl_a <= dl_addr[23:1]; dl_d <= dl_data; end
	logic dl_done = 0;
	assign dl_busy = dl_done != dl_t;
	always_ff @(posedge clk2x) begin
		prg_ok <= 0;
		if (busy0) begin
			if (k0 == t0) begin
				busy0 <= 0; prg_rd <= q0;
				if (w0) dl_done <= dl_s; else prg_ok <= 1;
			end
		end else if (dl_s != dl_t) begin
			busy0 <= 1; w0 <= 1; a0 <= {2'b00, dl_a}; d0 <= dl_d; t0 <= ~t0; dl_s <= dl_t;
		end else if (prg_req && !prg_ok) begin
			busy0 <= 1; w0 <= 0; a0 <= {5'b00000, prg_ra, 2'd0}; t0 <= ~t0;
		end
		if (init) busy0 <= 0;
	end

	// port 1: tiles and samples
	logic [3:0] who = 0; wire busy1 = |who;
	always_ff @(posedge clk) begin
		{snd_ok, b0_ok, b1_ok, fg_ok} <= 0;
		if (busy1) begin
			if (k1 == t1) begin tile_rd <= q1; {snd_ok, b0_ok, b1_ok, fg_ok} <= who; who <= 0; end
		end else if (!(snd_ok | b0_ok | b1_ok | fg_ok)) begin
			if (snd_req)     begin who <= 4'b1000; a1 <= 25'h0300000 + {4'd0, snd_ra, 2'd0}; t1 <= ~t1; end
			else if (fg_req) begin who <= 4'b0001; a1 <= {8'b00100010, 1'b0, fg_ra, 2'd0}; t1 <= ~t1; end
			else if (b0_req) begin who <= 4'b0100; a1 <= {6'b000010, b0_bank, b0_ra, 2'd0}; t1 <= ~t1; end
			else if (b1_req) begin who <= 4'b0010; a1 <= {6'b000011, b1_bank, b1_ra, 2'd0}; t1 <= ~t1; end
		end
		if (init) who <= 0;
	end

	// port 2: sprites
	logic busy2 = 0;
	always_ff @(posedge clk) begin
		sp_ok <= 0;
		if (busy2) begin
			if (k2 == t2) begin busy2 <= 0; sp_rd <= q2; sp_ok <= 1; end
		end else if (sp_req && !sp_ok) begin
			busy2 <= 1; a2 <= {5'b00010, sp_ra, 2'd0}; t2 <= ~t2;
		end
		if (init) busy2 <= 0;
	end

	sdram u_sdram (
		.SDRAM_DQ, .SDRAM_A, .SDRAM_DQML, .SDRAM_DQMH, .SDRAM_BA, .SDRAM_nCS, .SDRAM_nWE, .SDRAM_nRAS, .SDRAM_nCAS,
		.SDRAM_CLK(), .SDRAM_CKE,
		.init, .clk(clk2x),
		.addr0(a0), .wrl0(w0),   .wrh0(w0),   .din0(d0),    .dout0(q0), .req0(t0), .ack0(k0),
		.addr1(a1), .wrl1(1'b0), .wrh1(1'b0), .din1(16'd0), .dout1(q1), .req1(t1), .ack1(k1),
		.addr2(a2), .wrl2(1'b0), .wrh2(1'b0), .din2(16'd0), .dout2(q2), .req2(t2), .ack2(k2));
endmodule
