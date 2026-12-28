//
// Object board: Z80 with up to 256K, and a 256 x 256 picture into which a blitter copies squares of
// 8, 16, 32 or 64 dots.
//
module sprite
(
	input             clk, reset, pause,
	input       [3:0] rate,
	input             irq_set,

	input             cpu_reset, run,
	output            running,
	output      [1:0] bank,          // the one the main board sees, the processor has its own

	// processor memory in the SDRAM
	output            mem_start, mem_we,
	output     [17:0] mem_addr,
	output      [7:0] mem_din,
	input       [7:0] mem_q,
	input             mem_late,

	// blitter: 8 dots
	output reg        blt_req,       // one clock
	output reg [14:0] blt_addr,
	input      [63:0] blt_q,
	input             blt_ok,        // one clock

	input       [7:0] h, v,
	output      [7:0] pix,
	output      [2:0] level
);
wire [15:0] a;
wire  [7:0] dout, pio0_q, pio1_q, pio2_q, pa0, pb0, pa1, pb1, pa2, pb2, fb_disp;
wire        io_rd, io_wr, io_wr_stb, busak, mem_rd, mem_wr, pb2_wr;
reg         irq = 0;

assign running = ~busak & ~cpu_reset;

wire cs = a[7:4] == 4'hC;
wire [7:0] din = io_rd ? (cs & a[3:2] == 2'd0 ? pio0_q : cs & a[3:2] == 2'd1 ? pio1_q : cs & a[3:2] == 2'd2 ? pio2_q : 8'h00) : mem_q;

// The processor waits when it writes to the blitter or its picture while the blitter works
reg  busy = 0;
wire blt_port = io_wr & (a[7:4] == 4'h8) & (a[3:2] == 2'd0 || a[3:2] == 2'd3);
wire reg_stb;

cpu cpu
(
	.clk(clk), .reset(reset | cpu_reset), .pause(pause), .rate(rate), .hold(mem_late), .irq(irq), .wait_n(~(blt_port & busy)), .busrq(~run), .busak(busak),
	.a(a), .dout(dout), .din(din), .mem_rd(mem_rd), .mem_wr(mem_wr), .io_rd(io_rd), .io_wr(io_wr), .inta(),
	.mem_start(mem_start), .io_wr_stb(), .mem_wr_stb(), .io_rd_end(), .inta_end(), .fetch_end(), .ce()
);

reg  iowr_d = 0;
always @(posedge clk) iowr_d <= io_wr;
assign io_wr_stb = io_wr & ~iowr_d;
assign reg_stb = io_wr_stb & (a[7:4] == 4'h8);
reg  pend = 0;
wire blt_stb = (blt_port & io_wr_stb | pend) & ~busy;
always @(posedge clk) begin
	if (blt_port & io_wr_stb & busy) pend <= 1;
	if (blt_stb | reset) pend <= 0;
end

z80pio pio0 (.clk(clk), .reset(reset | cpu_reset), .wr(io_wr_stb & cs & (a[3:2] == 2'd0)), .addr(a[1:0]), .din(dout), .dout(pio0_q),
	.pa_i(8'h00), .pb_i(8'hFF), .pa_o(pa0), .pb_o(pb0), .pa_wr(), .pb_wr());
z80pio pio1 (.clk(clk), .reset(reset | cpu_reset), .wr(io_wr_stb & cs & (a[3:2] == 2'd1)), .addr(a[1:0]), .din(dout), .dout(pio1_q),
	.pa_i(8'hFF), .pb_i(8'hFF), .pa_o(pa1), .pb_o(pb1), .pa_wr(), .pb_wr());
z80pio pio2 (.clk(clk), .reset(reset | cpu_reset), .wr(io_wr_stb & cs & (a[3:2] == 2'd2)), .addr(a[1:0]), .din(dout), .dout(pio2_q),
	.pa_i(8'hFF), .pb_i(8'hFF), .pa_o(pa2), .pb_o(pb2), .pa_wr(), .pb_wr(pb2_wr));

////////////////////   MEMORY BANKS   ////////////////////

// The first write to port CA after one to 84 is for the blitter. All others: bits 1..0 the main board, 3..2 the processor
reg       code_new = 0;
reg [1:0] main_bank = 0, cpu_bank = 0, src_bank = 0;
assign bank     = main_bank;
assign mem_we   = mem_wr;
assign mem_addr = {cpu_bank, a};
assign mem_din  = dout;

////////////////////   BLITTER   ////////////////////

reg  [7:0] code_hi = 0, py = 0;
reg  [7:0] px, y0;
reg  [6:0] size, last_y;
reg  [6:0] x, y;
reg        erase, side, draw;
reg  [9:0] left;                     // groups of 8 dots still to fetch
reg [17:0] src;
// A square ends with the block of memory of its size: one that starts further down in it has fewer lines
wire [5:0] skip_y = pa0[1:0] == 2'd0 ? 6'd0 : pa0[1:0] == 2'd1 ? {2'd0, dout[7:6], 2'd0} : pa0[1:0] == 2'd2 ? {1'b0, code_hi[1:0], dout[7:6], 1'b0} : {code_hi[3:0], dout[7:6]};
reg        have_next, wait_next;
reg [63:0] line, next_line;
reg        have;
reg        fb_we = 0;
reg [15:0] fb_addr;
reg  [7:0] fb_din;

wire [7:0] xpos = px + {1'b0, x};
wire [7:0] dot  = line[7:0];

always @(posedge clk) begin
	blt_req <= 0; fb_we <= 0;

	if (reg_stb & (a[3:2] == 2'd1)) begin code_hi <= dout; code_new <= 1; end   // 84
	if (reg_stb & (a[3:2] == 2'd2)) py <= dout;                                 // 88
	if (blt_stb) begin
		if (~a[3]) begin                                       // 80: code low, start
			busy <= 1; x <= 0; y <= 0;
			px <= pa2; y0 <= py;
			size <= pa0[6:0] == 7'd0 ? 7'd7 : pa0[6:0] == 7'd1 ? 7'd15 : pa0[6:0] == 7'd2 ? 7'd31 : 7'd63;
			last_y <= pa0[6:0] == 7'd0 ? 7'd7 : pa0[6:0] == 7'd1 ? 7'd15 - skip_y : pa0[6:0] == 7'd2 ? 7'd31 - skip_y : 7'd63 - skip_y;
			if (pa0[6:2] != 0) busy <= 0;
			erase <= {code_hi, dout} == 0;
			side  <= pb0[6]; draw <= pb0[1];
			src   <= {src_bank, code_hi, dout[7:6], 6'd0};
			left <= pa0[1:0] == 2'd0 ? 10'd8 : pa0[1:0] == 2'd1 ? 10'd32 - {3'd0, skip_y, 1'd0} : pa0[1:0] == 2'd2 ? 10'd128 - {2'd0, skip_y, 2'd0} : 10'd512 - {1'b0, skip_y, 3'd0};
			have <= 0; have_next <= 0; wait_next <= 0;
		end
		else begin fb_we <= 1; fb_addr <= {py, pa2}; fb_din <= dout; end   // 8C: one dot
	end

	if (busy) begin
		// two groups of 8 dots ahead
		if (~erase & ~wait_next & ~have_next & left != 0) begin blt_req <= 1; left <= left - 1'd1; blt_addr <= src[17:3]; src <= src + 18'd8; wait_next <= 1; end
		if (wait_next & blt_ok) begin next_line <= blt_q; have_next <= 1; wait_next <= 0; end
		if (~have & have_next) begin line <= next_line; have <= 1; have_next <= 0; end

		if (erase | have) begin
			fb_we   <= erase | (dot != 0 & draw & (side ? xpos >= 8'd64 : xpos < 8'd191));
			fb_addr <= {y0 + {1'b0, y}, xpos};
			fb_din  <= erase ? 8'd0 : dot;
			line    <= {8'd0, line[63:8]};
			x <= x + 1'd1;
			if (x[2:0] == 3'd7) begin
				if (have_next) begin line <= next_line; have_next <= 0; end
				else have <= 0;
			end
			if (x == size) begin
				x <= 0; y <= y + 1'd1;
				if (y == last_y) busy <= 0;
			end
		end
	end

	if (pb2_wr) begin
		if (code_new) begin src_bank <= pb2[1:0]; code_new <= 0; end
		else begin main_bank <= pb2[1:0]; cpu_bank <= pb2[3:2]; end
	end

	if (irq_set) irq <= 1;
	if (io_wr_stb & a[7:0] == 8'h9C) irq <= 0;                   // the program ends its interrupt itself
	if (reset) begin irq <= 0; busy <= 0; code_new <= 0; src_bank <= 0; main_bank <= 0; cpu_bank <= 0; code_hi <= 0; py <= 0; end
end

////////////////////   PICTURE   ////////////////////

// pa0 while it is shown: 4..2 level, 5 out of the processor's hands, 6 show
assign level = pa0[4:2];
wire flip = pb0[2];
wire [7:0] dx = (h + pa1) ^ {8{flip}};
wire [7:0] dy = (v + pb1) ^ {8{flip}};
dpram #(16) picture
(
	.clk(clk), .a_addr(fb_addr), .a_din(fb_din), .a_we(fb_we), .a_q(),
	.b_addr({dy, dx}), .b_din(8'd0), .b_we(1'b0), .b_q(fb_disp)
);
reg show_d;
always @(posedge clk) show_d <= pa0[6];
assign pix = show_d ? fb_disp : 8'd0;
endmodule
