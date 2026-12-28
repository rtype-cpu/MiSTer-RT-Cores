// Sound board: 68000 at 8 MHz, 128 KB program, 8 KB RAM, mailbox, K054539
module sound(
	input             clk,            // 48 MHz
	input             reset,          // whole board
	input             pause,
	input             cpu_run,        // main board lets the 68000 run

	input             rom_wr,
	input      [16:0] rom_a,
	input       [7:0] rom_d,

	input             h_wr,
	input       [2:0] h_a,
	input       [7:0] h_d,
	output      [7:0] h_q,

	output            smp_req,
	output     [19:0] smp_a,
	input             smp_ack,
	input       [7:0] smp_q,

	input             echo_mame,
	output signed [15:0] left, right,
	output            sample,

	output            dbg_wr,         // register writes, for simulation
	output      [9:0] dbg_a,
	output      [7:0] dbg_d,
	output            dbg_late,
	output     [23:0] dbg_pc
);
reg [2:0] div = 0;
always @(posedge clk) if(!pause) div <= div == 3'd5 ? 3'd0 : div + 3'd1;
wire phi1 = div == 3'd0 & ~pause, phi2 = div == 3'd3 & ~pause;
reg [15:0] rs = '1;
always @(posedge clk) if(reset | ~cpu_run) rs <= '1; else if(phi2) rs <= rs << 1;

wire [23:1] eab;
wire [15:0] cpu_do;
reg  [15:0] cpu_di;
wire        rwn, asn, udsn, ldsn, fc0, fc1, fc2;
reg         dtackn = 1;
wire        iack = fc0 & fc1 & fc2 & ~asn;
wire        irq5, irq6;
wire  [2:0] ipl = irq6 ? 3'd6 : irq5 ? 3'd5 : 3'd0;
fx68k cpu(
	.clk(clk), .HALTn(1'b1), .extReset(rs[15]), .pwrUp(reset), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(), .VMAn(), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(),
	.oRESETn(), .oHALTEDn(), .DTACKn(dtackn), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(~ipl[2]), .iEdb(cpu_di), .oEdb(cpu_do), .eab(eab)
);
wire       as     = ~asn & ~iack;
wire       ds     = as & ~(udsn & ldsn);
wire [3:0] page   = eab[23:20];
wire       cs_ram = page == 4'd1, cs_mb = page == 4'd2, cs_pcm = page == 4'd4;

reg [7:0] romh[65536], roml[65536], ramh[4096], raml[4096];
reg [15:0] rom_q, ram_q;
reg ds_old = 0;
wire acc = ds & ~ds_old;
always @(posedge clk) begin
	ds_old <= ds;
	if(rom_wr) begin if(rom_a[0]) roml[rom_a[16:1]] <= rom_d; else romh[rom_a[16:1]] <= rom_d; end
end
always @(posedge clk) rom_q <= {romh[eab[16:1]],roml[eab[16:1]]};
always @(posedge clk) begin
	if(acc & ~rwn & cs_ram & ~udsn) ramh[eab[12:1]] <= cpu_do[15:8];
	if(acc & ~rwn & cs_ram & ~ldsn) raml[eab[12:1]] <= cpu_do[7:0];
	ram_q <= {ramh[eab[12:1]],raml[eab[12:1]]};
end

// both sound chips have eight bits and take every address: a word is two accesses
reg        x_run = 0, x_lo = 0, x_go = 0, x_done = 0; reg [1:0] x_w; reg [15:0] x_q;
wire [9:0] x_a  = {eab[9:1],x_lo};
wire [7:0] x_d  = x_lo ? cpu_do[7:0] : cpu_do[15:8];
wire [7:0] mb_q, pcm_q; wire pcm_busy;
wire       chip = cs_mb | cs_pcm;
always @(posedge clk) begin
	x_go <= 0;
	if(acc && chip) begin x_run <= 1; x_lo <= udsn; x_go <= 1; x_w <= 0; end
	else if(x_run && !x_go) begin
		if(x_w != 2'd3) x_w <= x_w + 1'd1;
		else if(!pcm_busy) begin
			if(x_lo) x_q[7:0] <= cs_mb ? mb_q : pcm_q; else x_q[15:8] <= cs_mb ? mb_q : pcm_q;
			if(!x_lo && !ldsn) begin x_lo <= 1; x_go <= 1; x_w <= 0; end
			else begin x_run <= 0; x_done <= 1; end
		end
	end
	if(!ds) begin x_done <= 0; x_run <= 0; end
	dtackn <= !(as && (chip ? x_done : 1'b1));
	cpu_di <= page == 0 ? rom_q : cs_ram ? ram_q : chip ? x_q : 16'd0;
	if(reset) begin x_run <= 0; x_done <= 0; end
end
k056800 mailbox(
	.clk, .reset, .h_wr, .h_a, .h_d, .h_q,
	.s_wr(x_go & cs_mb & ~rwn), .s_a(x_a[2:0]), .s_d(x_d), .s_q(mb_q), .irq(irq6)
);
k054539 pcm(
	.clk, .reset, .pause, .cs(x_go & cs_pcm), .we(~rwn), .a(x_a), .d(x_d), .q(pcm_q), .busy(pcm_busy), .irq(irq5),
	.rom_req(smp_req), .rom_a(smp_a), .rom_ack(smp_ack), .rom_q(smp_q),
	.echo_mame, .left, .right, .sample, .late(dbg_late)
);
assign dbg_wr = x_go & cs_pcm & ~rwn; assign dbg_a = x_a; assign dbg_d = x_d;
assign dbg_pc = {eab,1'b0};
endmodule
