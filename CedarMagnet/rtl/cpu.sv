//
// Z80 at 40 MHz / (rate + 1), rate 9 is 4 MHz, with one-clock strobes. hold stops it between two clocks, for memory that is late.
//
module cpu
(
	input             clk,           // 40 MHz
	input             reset, pause, hold,
	input       [3:0] rate,
	input             irq,           // level
	input             wait_n,
	input             busrq,         // the main board wants the memory
	output            busak,

	output     [15:0] a,
	output      [7:0] dout,
	input       [7:0] din,
	output            mem_rd,        // levels
	output            mem_wr,
	output            io_rd,
	output            io_wr,
	output            inta,
	output            mem_start,     // one clock, a memory access begins (address and data are valid)
	output            io_wr_stb,     // one clock, end of the write
	output            mem_wr_stb,
	output            io_rd_end,     // one clock, after the read
	output            inta_end,
	output            fetch_end,     // one clock, an instruction byte was taken
	output reg        ce             // processor clock
);
reg [3:0] div = 0;
reg       ce_p = 0, ce_n = 0;
wire      run = ~pause & ~hold;
wire      last = div >= rate;
always @(posedge clk) begin
	ce_p <= 0; ce_n <= 0;
	if (run) begin
		div <= last ? 4'd0 : div + 1'd1;
		ce_p <= last;
		ce_n <= div == {1'b0, rate[3:1]};
	end
end
assign ce = ce_p;

wire m1_n, mreq_n, iorq_n, rd_n, wr_n, busak_n;
T80pa z80
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n), .WAIT_n(wait_n), .INT_n(~irq), .NMI_n(1'b1),
	.BUSRQ_n(~busrq), .BUSAK_n(busak_n), .M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(di), .DO(dout)
);
// T80 takes the interrupt vector a little after IORQ has ended
reg [7:0] vec;
reg       vec_hold = 0;
wire [7:0] di = vec_hold & ~inta ? vec : din;
always @(posedge clk) begin
	if (inta) begin vec <= din; vec_hold <= 1; end
	else if (mem_rd) vec_hold <= 0;
end
assign busak  = ~busak_n;
assign mem_rd = ~mreq_n & ~rd_n & ~busak;
assign mem_wr = ~mreq_n & ~wr_n & ~busak;
assign io_rd  = ~iorq_n & ~rd_n & m1_n & ~busak;
assign io_wr  = ~iorq_n & ~wr_n & ~busak;
assign inta   = ~iorq_n & ~m1_n;

reg mem_d, mwr_d, iowr_d, iord_d, inta_d, f_d;
wire mem = mem_rd | mem_wr;
always @(posedge clk) begin
	mem_d <= mem; mwr_d <= mem_wr; iowr_d <= io_wr; iord_d <= io_rd; inta_d <= inta; f_d <= mem_rd & ~m1_n;
end
assign mem_start  = mem & ~mem_d;
assign mem_wr_stb = mem_wr & ~mwr_d;
assign io_wr_stb  = io_wr & ~iowr_d;
assign io_rd_end  = ~io_rd & iord_d;
assign inta_end   = ~inta & inta_d;
assign fetch_end  = ~(mem_rd & ~m1_n) & f_d;
endmodule
