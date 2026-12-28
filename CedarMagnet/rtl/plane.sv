//
// Picture board: Z80 with 64K, and a 256 x 256 picture with one byte per dot that it fills
// through a port with an address counter. There are two of these.
//
module plane
(
	input             clk, reset, pause,
	input       [3:0] rate,
	input             irq_set,       // one clock, start of the vertical blanking

	input             cpu_reset, run,        // from the main board
	output            running,
	input      [15:0] win_addr,      // main board, while the processor stands still
	input       [7:0] win_din,
	input             win_we,
	output      [7:0] win_q,

	input       [7:0] h, v,          // place in the picture
	output      [7:0] pix,           // two clocks later, 0 = nothing here
	output      [2:0] level
);
wire [15:0] a;
wire  [7:0] dout, ram_q, fb_q, pio0_q, pio1_q, pa0, pb0, pa1, pb1, fb_disp;
wire        mem_wr_stb, io_rd, io_wr_stb, io_rd_end, inta_end, busak;
reg         irq = 0;
reg   [7:0] fx = 0, fy = 0;

assign running = ~busak & ~cpu_reset;

wire [7:0] din = io_rd ? (a[3:0] == 4'hC ? fb_q : ~a[3] & ~a[2] ? pio0_q : ~a[3] ? pio1_q : 8'h00) : ram_q;

cpu cpu
(
	.clk(clk), .reset(reset | cpu_reset), .pause(pause), .rate(rate), .hold(1'b0), .irq(irq), .wait_n(1'b1), .busrq(~run), .busak(busak),
	.a(a), .dout(dout), .din(din), .mem_rd(), .mem_wr(), .io_rd(io_rd), .io_wr(), .inta(),
	.mem_start(), .io_wr_stb(io_wr_stb), .mem_wr_stb(mem_wr_stb), .io_rd_end(io_rd_end), .inta_end(inta_end), .fetch_end(), .ce()
);

wire bus = busak | cpu_reset;
dpram #(16) ram
(
	.clk(clk), .a_addr(bus ? win_addr : a), .a_din(bus ? win_din : dout), .a_we(bus ? win_we : mem_wr_stb), .a_q(ram_q),
	.b_addr(16'd0), .b_din(8'd0), .b_we(1'b0), .b_q()
);
assign win_q = ram_q;

wire cs = a[7:4] == 4'hC;
z80pio pio0 (.clk(clk), .reset(reset | cpu_reset), .wr(io_wr_stb & cs & (a[3:2] == 2'd0)), .addr(a[1:0]), .din(dout), .dout(pio0_q),
	.pa_i(8'h00), .pb_i(8'hFF), .pa_o(pa0), .pb_o(pb0), .pa_wr(), .pb_wr());
z80pio pio1 (.clk(clk), .reset(reset | cpu_reset), .wr(io_wr_stb & cs & (a[3:2] == 2'd1)), .addr(a[1:0]), .din(dout), .dout(pio1_q),
	.pa_i(8'hFF), .pb_i(8'hFF), .pa_o(pa1), .pb_o(pb1), .pa_wr(), .pb_wr());

// pa0: 0 count along the line, 1 count down the lines, 4..2 level, 5 out of the processor's hands, 6 show
assign level = pa0[4:2];
wire shown = pa0[6];
wire flip  = pb0[0];

// The counters go around, they do not carry into each other
always @(posedge clk) begin
	if (io_wr_stb & cs) case (a[3:0])
		4'hD: fx <= dout;
		4'hE: fy <= dout;
		default: ;
	endcase
	if ((io_wr_stb | io_rd_end) & cs & (a[3:0] == 4'hC)) begin
		if (pa0[0]) fx <= fx + 1'd1; else fy <= fy + 1'd1;
	end
	if (irq_set) irq <= 1;
	if (inta_end) irq <= 0;
	if (reset) begin irq <= 0; fx <= 0; fy <= 0; end
end

wire [7:0] dx = (h + pa1) ^ {8{flip}};
wire [7:0] dy = (v + pb1) ^ {8{flip}};
dpram #(16) picture
(
	.clk(clk), .a_addr({fy, fx}), .a_din(dout), .a_we(io_wr_stb & cs & (a[3:0] == 4'hC)), .a_q(fb_q),
	.b_addr({dy, dx}), .b_din(8'd0), .b_we(1'b0), .b_q(fb_disp)
);
reg show_d;
always @(posedge clk) show_d <= shown;
assign pix = show_d ? fb_disp : 8'd0;
endmodule
