// Simulation only, about 20 times as fast as tb: the main processor with its memories, clocked only where it can change.
// For long runs that look for the first difference to MAME's processor.
module main_top (input clk, cen_p, cen_n, reset, irq, snd_busy, input [7:0] dsw1, dsw2, p1, sys, output [15:0] a, output [7:0] dout, output mem_wr, m1, ack);
reg [7:0] rom[0:65535] /*verilator public_flat_rw*/, ram[0:8191] /*verilator public_flat_rw*/, vram[0:2047] /*verilator public_flat_rw*/, obj[0:255] /*verilator public_flat_rw*/, pal[0:1023];
wire m1_n, mreq_n, iorq_n, rd_n, wr_n; reg bank = 0;
assign mem_wr = ~mreq_n & ~wr_n, m1 = ~m1_n & ~mreq_n, ack = ~m1_n & ~iorq_n;
wire [9:0] pa = {bank, a[9], a[7:0]};
reg [7:0] din;
always @* casez (a)
	default: din = rom[a];
	16'b1100_????_????_????: din = vram[a[10:0]];
	16'b1101_00??_????_????: din = 0;
	16'b1101_01??_????_????: din = (a[1:0] == 1) ? {7'h7E, ~snd_busy} : 8'h00;
	16'b1101_10??_????_????: din = (a[2:0] == 0) ? dsw1 : (a[2:0] == 1) ? dsw2 : (a[2:0] == 4) ? p1 : (a[2:0] == 6) ? sys : 8'h00;
	16'b1101_1100_????_????: din = obj[a[7:0]];
	16'b1101_1101_????_????, 16'b1101_1110_????_????: din = pal[pa];
	16'b1101_1111_????_????: din = 0;
	16'b111?_????_????_????: din = ram[a[12:0]];
endcase
always @(posedge clk) if (mem_wr) casez (a)
	default: ;
	16'b1100_????_????_????: vram[a[10:0]] <= dout;
	16'b1101_1100_????_????: obj[a[7:0]] <= dout;
	16'b1101_1101_????_????, 16'b1101_1110_????_????: pal[pa] <= dout;
	16'b1101_1111_????_??11: bank <= dout[5];
	16'b111?_????_????_????: ram[a[12:0]] <= dout;
endcase
T80pa_core u (.RESET_n(~reset), .CLK(clk), .CLK_P(clk), .CEN_p(cen_p), .CEN_n(cen_n), .WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(a), .DI(~iorq_n ? 8'hFF : din), .DO(dout), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule
