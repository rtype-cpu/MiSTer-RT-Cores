//
// Sound board: Z80 with 64K, two CTC, two AY-3-8910 and an MSM5205 that gets its samples through
// a 16 step FIFO.
//
module sound
(
	input                clk, reset, pause,

	input                cpu_reset, run,
	output               running,
	input         [15:0] win_addr,
	input          [7:0] win_din,
	input                win_we,
	output         [7:0] win_q,

	input                cmd_wr,       // one clock
	input          [7:0] cmd,

	output reg signed [15:0] audio
);
wire [15:0] a;
wire  [7:0] dout, ram_q, ctc0_q, ctc1_q, vec0, vec1, ay1_a;
wire        mem_wr_stb, io_rd, io_wr, io_wr_stb, io_rd_end, inta, inta_end, fetch_end, busak, ce;

assign running = ~busak & ~cpu_reset;

////////////////////   CLOCKS   ////////////////////

// slow: 1 MHz, 500 kHz, 250 kHz
reg [4:0] d20 = 0;
reg [2:0] slow = 0;
always @(posedge clk) if (~pause) begin
	d20 <= d20 == 5'd19 ? 5'd0 : d20 + 1'd1;
	if (d20 == 5'd19) slow <= slow + 1'd1;
end
wire ce_2m = d20 == 5'd19 & ~pause;
wire c2m   = d20 >= 5'd10;

////////////////////   PROCESSOR   ////////////////////

reg  [7:0] latch = 0;
reg        latch_new = 0;
wire       int0, int1, ieo0, ieo1, serve0, serve1;

wire [7:0] din = inta  ? (int1 ? vec1 : int0 ? vec0 : 8'hFF) :
                 io_rd ? (a[7:2] == 6'd0 ? ctc0_q : a[7:2] == 6'd1 ? ctc1_q : a[7:0] == 8'h14 ? latch : 8'hFF) : ram_q;

cpu cpu
(
	.clk(clk), .reset(reset | cpu_reset), .pause(pause), .rate(4'd9), .hold(1'b0), .irq(int0 | int1 | latch_new), .wait_n(1'b1), .busrq(~run), .busak(busak),
	.a(a), .dout(dout), .din(din), .mem_rd(), .mem_wr(), .io_rd(io_rd), .io_wr(io_wr), .inta(inta),
	.mem_start(), .io_wr_stb(io_wr_stb), .mem_wr_stb(mem_wr_stb), .io_rd_end(io_rd_end), .inta_end(inta_end), .fetch_end(fetch_end), .ce(ce)
);

wire bus = busak | cpu_reset;
dpram #(16) ram
(
	.clk(clk), .a_addr(bus ? win_addr : a), .a_din(bus ? win_din : dout), .a_we(bus ? win_we : mem_wr_stb), .a_q(ram_q),
	.b_addr(16'd0), .b_din(8'd0), .b_we(1'b0), .b_q()
);
assign win_q = ram_q;

always @(posedge clk) begin
	if (io_rd_end & (a[7:0] == 8'h14)) latch_new <= 0;
	if (cmd_wr) begin latch <= cmd; latch_new <= 1; end
	if (reset) begin latch <= 0; latch_new <= 0; end
end

// The CTC watch for ED 4D
reg  [7:0] op = 0;
reg        ed = 0, reti = 0;
always @(posedge clk) begin
	reti <= 0;
	op <= ram_q;
	if (fetch_end) begin ed <= op == 8'hED; reti <= ed & (op == 8'h4D); end
	if (reset | cpu_reset) ed <= 0;
end

////////////////////   CTC   ////////////////////

wire [3:0] zc0;
reg        trg3 = 0;
wire       ck2 = ay1_a[6] ? slow[0] : ay1_a[5] ? slow[1] : ay1_a[4] ? slow[2] : 1'b0;
wire       ctc_reset = reset | cpu_reset;

// CTC 0 also gets through while an interrupt of CTC 1 is being served: that handler takes 2.2 ms, longer
// than the 16 samples of the FIFO last, and lets interrupts in at its start.
z80ctc ctc1
(
	.clk(clk), .ce(ce), .reset(ctc_reset), .cs_wr(io_wr_stb & (a[7:2] == 6'd1)), .addr(a[1:0]), .din(dout), .dout(ctc1_q),
	.trg({1'b0, {3{slow[0]}}}), .zc(), .int_req(int1), .iei(1'b1), .ieo(ieo1), .serving(serve1), .ack(inta_end), .reti(reti), .vector(vec1)
);
z80ctc ctc0
(
	.clk(clk), .ce(ce), .reset(ctc_reset), .cs_wr(io_wr_stb & (a[7:2] == 6'd0)), .addr(a[1:0]), .din(dout), .dout(ctc0_q),
	.trg({trg3, ck2, c2m, c2m}), .zc(zc0), .int_req(int0), .iei(~int1), .ieo(ieo0), .serving(serve0), .ack(inta_end), .reti(reti & ~serve1), .vector(vec0)
);

////////////////////   SAMPLES   ////////////////////

// Every count of CTC 0 channel 2 takes one nibble out of the FIFO. 4 us later the FIFO shows the next
// one; when there is none the processor is asked for more. The MSM5205 takes the nibble after 32 us.
reg  [3:0] fifo [0:15];
reg  [3:0] wp = 0, rp = 0, q = 0;
reg  [4:0] cnt = 0;
reg        ready = 0;                // a nibble is at the output
reg  [3:0] t_shift = 0;              // 500 ns
reg  [6:0] t_step = 0;
wire       fifo_wr = io_wr_stb & (a[7:0] == 8'h08) & ~cnt[4];
wire       take    = zc0[2] & ready;
reg        step = 0;

always @(posedge clk) begin
	step <= 0;
	if (fifo_wr) begin fifo[wp] <= dout[3:0]; wp <= wp + 1'd1; end
	if (take) begin rp <= rp + 1'd1; ready <= 0; end
	cnt <= cnt + {4'd0, fifo_wr} - {4'd0, take};

	if (~ready & ~take & cnt != 0) begin
		q <= fifo[rp]; ready <= 1;
		if (t_shift == 0 & ~zc0[2]) trg3 <= 0;
	end
	if (ce_2m) begin
		if (t_shift != 0) begin
			t_shift <= t_shift - 1'd1;
			if (t_shift == 1) trg3 <= ~ready;
		end
		if (t_step != 0) begin
			t_step <= t_step - 1'd1;
			if (t_step == 1) step <= 1;
		end
	end
	if (zc0[2]) begin t_shift <= 4'd8; t_step <= 7'd88; trg3 <= 0; end   // 32 us and 6 clocks of 500 kHz

	if (ay1_a[0]) begin
		wp <= 0; rp <= 0; cnt <= 0;
		ready <= 0;
		if (t_shift == 0 & ~zc0[2]) trg3 <= 1;
	end
	if (ctc_reset) begin wp <= 0; rp <= 0; cnt <= 0; ready <= 0; trg3 <= 0; t_shift <= 0; t_step <= 0; end
end

wire signed [11:0] pcm;
msm5205 msm (.clk(clk), .reset(ay1_a[0]), .step(step), .din(q), .sound(pcm));

////////////////////   AY-3-8910   ////////////////////

reg  [3:0] reg0 = 0, reg1 = 0;
wire       w0 = io_wr & (a[7:2] == 6'd3), w1 = io_wr & (a[7:2] == 6'd4);
always @(posedge clk) begin
	if (w0 & ~a[0]) reg0 <= dout[3:0];
	if (w1 & ~a[0]) reg1 <= dout[3:0];
end
wire [9:0] snd0, snd1;
// AY-3-8910A: 16 levels, 16 envelope steps, period 0 plays as period 1
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay0
(
	.rst_n(~reset), .clk(clk), .clk_en(ce_2m), .addr(reg0), .cs_n(1'b0), .wr_n(~(w0 & a[0])), .din(dout), .sel(1'b1), .dout(),
	.sound(snd0), .A(), .B(), .C(), .sample(), .IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
wire [7:0] ioa1;
wire       ioa1_oe;
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(~reset), .clk(clk), .clk_en(ce_2m), .addr(reg1), .cs_n(1'b0), .wr_n(~(w1 & a[0])), .din(dout), .sel(1'b1), .dout(),
	.sound(snd1), .A(), .B(), .C(), .sample(), .IOA_in(8'hFF), .IOA_out(ioa1), .IOA_oe(ioa1_oe), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
assign ay1_a = ioa1;

wire signed [16:0] mix = $signed({3'b000, snd0, 4'd0}) + $signed({3'b000, snd1, 4'd0}) + $signed({{2{pcm[11]}}, pcm, 3'd0});
always @(posedge clk) audio <= mix > 17'sd32767 ? 16'sd32767 : mix[15:0];
endmodule
