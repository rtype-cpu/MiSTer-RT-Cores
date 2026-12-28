// Sound board: 6502 and YM2203, both at 1.5 MHz. Its NMI comes from bit 3 of
// the line counter, 976.6 Hz, and sets the tempo of the music.
module sound
(
	input             clk,
	input             ce,
	input             reset,
	input             v8,
	input       [7:0] latch,
	input             irq,
	output            latch_rd,
	input             dl_wr,
	input      [13:0] dl_addr,
	input       [7:0] dl_data,
	output signed [15:0] audio
);

wire [23:0] a;
wire  [7:0] dout, ram_q, rom_q, ym_q;
wire        rw;

wire ram_cs   = a[15:11] == 5'b00000;            // 0000-07FF
wire ym_cs    = a[15:1]  == 15'h2000;            // 4000-4001
wire latch_cs = a[15:0]  == 16'hA000;
assign latch_rd = ce & rw & latch_cs;

wire [7:0] din = !rw ? dout : ram_cs ? ram_q : ym_cs ? ym_q : latch_cs ? latch : &a[15:14] ? rom_q : 8'h00;

T65 cpu
(
	.Mode(2'b00), .BCD_en(1'b1), .Res_n(~reset), .Enable(ce), .Clk(clk), .Rdy(1'b1),
	.Abort_n(1'b1), .IRQ_n(~irq), .NMI_n(v8), .SO_n(1'b1),
	.R_W_n(rw), .A(a), .DI(din), .DO(dout)
);

dpram #(11) ram(.clk(clk), .a_addr(a[10:0]), .a_d(dout), .a_we(ce & ~rw & ram_cs), .a_q(ram_q), .b_addr(11'd0), .b_q());
rom   #(14) rom(.clk(clk), .we(dl_wr), .wa(dl_addr), .wd(dl_data), .a(a[13:0]), .q(rom_q));

wire        [9:0] psg;
wire signed [15:0] fm;
jt03 ym
(
	.rst(reset), .clk(clk), .cen(ce), .din(dout), .addr(a[0]), .cs_n(~ym_cs), .wr_n(rw),
	.dout(ym_q), .irq_n(), .IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(), .psg_B(), .psg_C(), .fm_snd(fm), .psg_snd(psg), .snd(), .snd_sample(), .debug_view()
);

// Constant level of the PSG taken out with a slow average, then both added.
reg [22:0] avg = 0;                 // average, 13 bits below the point
reg  [3:0] dv  = 0;
always @(posedge clk) if(ce) begin
	dv <= dv + 1'd1;
	if(dv == 0) avg <= avg + {13'd0, psg} - {13'd0, avg[22:13]};
end
wire signed [17:0] ps  = $signed({1'b0, psg, 7'd0}) - $signed({1'b0, avg[22:6]});
wire signed [17:0] mix = ps + {{2{fm[15]}}, fm};
reg signed [15:0] out;
always @(posedge clk) out <= (mix > 18'sd32767) ? 16'sd32767 : (mix < -18'sd32768) ? -16'sd32768 : mix[15:0];
assign audio = out;

endmodule
