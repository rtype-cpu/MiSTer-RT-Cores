//============================================================================
//  Toshiba T5182: a Z80 with a program ROM and 2 KB of RAM, as Seibu uses it
//  for sound and coins
//
//  0000 program  2000 RAM  4000 memory shared with the main CPU  8000 songs
//  Ports: 0x YM2151, 1x locks and interrupts, 2x state, 3x coins
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module t5182
(
	input             clk,
	input             cpu_clk,
	input             bus_clk,
	input             bus_step,     // the processor's inputs change
	input             cen_p,
	input             cen_n,
	input             rst_n,

	input             prog_wr,      // download
	input             song_wr,
	input      [14:0] dl_a,
	input       [7:0] dl_d,

	input       [6:0] main_a,       // shared memory, main CPU side
	input       [7:0] main_d,
	input             main_wr,
	output      [7:0] main_q,
	input             main_irq,     // one clock: tell the sound CPU
	input             main_lock,    // one clock: the main CPU uses the memory
	input             main_unlock,
	output reg        snd_lock,

	input       [1:0] coin,

	output            ym_cs,
	output            ym_wr,
	output            ym_a0,
	output      [7:0] ym_d,
	input       [7:0] ym_q,
	input             ym_irq_n
);

wire [15:0] a;
wire  [7:0] d;
reg   [7:0] di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         int_n = 1;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(di), .DO(d),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
wire mwr_now = ~mreq_n & ~wr_n;
wire iow_now = ~iorq_n & ~wr_n & m1_n;
reg  mwr_old = 0, iow_old = 0;
always @(posedge clk) {mwr_old, iow_old} <= {mwr_now, iow_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;

wire sel_ram = (a[15:13] == 3'd1), sel_shared = (a[15:14] == 2'd1);
wire [7:0] prog_q, song_q, ram_q, shared_q;
dpram #(13) prog (.clk(clk), .a_addr(dl_a[12:0]), .a_din(dl_d), .a_we(prog_wr), .a_dout(), .b_addr(a[12:0]), .b_dout(prog_q));
dpram #(15) song (.clk(clk), .a_addr(dl_a),       .a_din(dl_d), .a_we(song_wr), .a_dout(), .b_addr(a[14:0]), .b_dout(song_q));
dpram #(11) ram  (.clk(clk), .a_addr(a[10:0]), .a_din(d), .a_we(mwr & sel_ram), .a_dout(ram_q), .b_addr(11'd0), .b_dout());
dpram2 #(8) shared
(
	.clk(clk),
	.a_addr({1'b0, main_a}), .a_din(main_d), .a_we(main_wr), .a_dout(main_q),
	.b_addr(a[7:0]), .b_din(d), .b_we(mwr & sel_shared), .b_dout(shared_q)
);

assign ym_cs = ~iorq_n & m1_n & (a[6:4] == 3'd0);
assign ym_wr = iow_now & (a[6:4] == 3'd0);
`ifdef VERILATOR
wire ym_log = iow & (a[6:4] == 3'd0);
`endif
assign ym_a0 = a[0];
assign ym_d  = d;

// ---------------------------------------------------------------- locks and interrupts
// The YM2151 asks as long as its line is low, and each start of it is also
// kept until the program clears it.

reg lock_main = 0, irq_main = 0, irq_ym = 0, ym_old = 1;
always @(posedge clk) begin
	ym_old <= ym_irq_n;
	if (iow && a[6:4] == 3'd1) case (a[1:0])
		2'd0: snd_lock <= 1;
		2'd1: snd_lock <= 0;
		2'd2: irq_ym   <= 0;
		2'd3: irq_main <= 0;
	endcase
	if (~ym_irq_n & ym_old) irq_ym <= 1;
	if (main_irq)    irq_main  <= 1;
	if (main_lock)   lock_main <= 1;
	if (main_unlock) lock_main <= 0;
	if (!rst_n) {snd_lock, lock_main, irq_main, irq_ym} <= 0;
end

always @(posedge bus_clk) if (bus_step) begin
	int_n <= ~(irq_main | irq_ym | ~ym_irq_n);
	di    <= !iorq_n ? (!m1_n ? 8'hFF : (a[6:4] == 3'd0) ? ym_q : (a[6:4] == 3'd2) ? {6'd0, irq_main, lock_main} :
	                   (a[6:4] == 3'd3) ? {6'd0, coin} : 8'h00) :
	         a[15] ? song_q : sel_shared ? shared_q : sel_ram ? ram_q : prog_q;
end

endmodule
