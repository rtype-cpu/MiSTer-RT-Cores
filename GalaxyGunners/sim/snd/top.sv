module top (input sclk, yclk, reset, p1, input [7:0] latch, input nmi, input ym_wr, ym_a0, input [7:0] ym_d,
	output we, output [19:0] sa, output [7:0] sdout, output signed [15:0] left, right, output irq_n, output rd_latch, output rd);
assign rd = srd;
wire swr /* verilator public_flat_rd */, sio /* verilator public_flat_rd */, sinta, srd; wire [7:0] ym_q /* verilator public_flat_rd */;
reg [7:0] rom [0:65535] /* verilator public_flat_rw */; reg [7:0] ram [0:8191] /* verilator public_flat_rd */;
initial for (int i = 0; i < 8192; i++) ram[i] = 0;
wire [7:0] sdin = sinta ? 8'h20 : sio ? (sa[15:0] == 16'h80 ? latch : sa[15:1] == 15'h80 ? ym_q : 8'h00) : sa[19:13] == 0 ? ram[sa[12:0]] : &sa[19:18] ? rom[sa[15:0]] : 8'h00;
assign we = swr & sio & sa[15:1] == 15'h80;
assign rd_latch = srd & sio & sa[15:0] == 16'h80;
always @(posedge sclk) if (swr & ~sio & sa[19:13] == 0) ram[sa[12:0]] <= sdout;
cpu8088 cpu (.clk(sclk), .ce(1'b1), .reset_n(~reset), .addr(sa), .din(sdin), .dout(sdout), .rd(srd), .wr(swr), .io(sio), .inta(sinta), .t1(), .t3(), .intr(~irq_n), .nmi);
jt51 ym (.rst(reset), .clk(yclk), .cen(1'b1), .cen_p1(p1), .cs_n(~ym_wr), .wr_n(1'b0), .a0(ym_a0), .din(ym_d), .dout(ym_q), .ct1(), .ct2(), .irq_n, .sample(), .left(), .right(), .xleft(left), .xright(right));
endmodule
