// The Hand / Got-Ya main board: CPU, memory, registers.
// Drawn from the Got-Ya schematics (12 MHz crystal, 3 MHz Z80).
module thehand_board
(
	input             clk,        // 48 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] p1, p2, dsw,
	input             osd_flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output     [15:0] audio,

	// for simulation
	output     [15:0] dbg_a,
	output      [7:0] dbg_do,
	output            dbg_we,
	output            dbg_busy
);

`ifdef SIM_FAST                          // four times faster to simulate, no picture
localparam DIV = 4'd4;
`else
localparam DIV = 4'd1;
`endif
reg       held = 0;                      // paused, see the interrupt below
reg [3:0] div = 3;
always @(posedge clk) div <= div + DIV;
wire   ce_cpu = (div == 15) & ~held;

////////////////   CPU   ////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n;
reg         int_n = 1;
wire        cpu_rst_n;

tv80s_cen cpu
(
	.reset_n(cpu_rst_n), .clk(clk), .cen(ce_cpu), .wait_n(1'b1), .int_n(int_n), .nmi_n(1'b1), .busrq_n(1'b1),
	.m1_n(m1_n), .mreq_n(mreq_n), .iorq_n(iorq_n), .rd_n(rd_n), .wr_n(wr_n), .rfsh_n(rfsh_n), .halt_n(), .busak_n(),
	.A(a), .di(cpu_di), .dout(cpu_do)
);

wire wr = ~mreq_n & ~wr_n;
reg  wr_old;
always @(posedge clk) wr_old <= wr;
wire we = wr & ~wr_old;                 // one clock for each write

wire cs_ram  = (a[15:12] == 4'h5) & ~a[11];
wire cs_io   = (a[15:12] == 4'h6);
wire cs_code = (a[15:11] == 5'b11000);
wire cs_col  = (a[15:11] == 5'b11001);
wire cs_stat = (a[15:11] == 5'b11010) & ~a[10];

wire [7:0] rom_q, ram_q, code_q, col_q, stat_q;

`ifdef SIM_RND
// For comparing long games. The program's random number at 5001 depends on
// whether the interrupt falls between its read and its write. Here, and in
// MAME by cap.lua, each read by the game code gets the next number of a list.
reg [15:0] pc = 0;
reg  [7:0] rn = 0;
reg        rnd_old = 0;
wire       rnd_rd  = m1_n & ~mreq_n & ~rd_n & (a == 16'h5001) & (pc >= 16'h0E00) & (pc < 16'h1000);
wire [7:0] rnd_val = rn * 8'd157 + rn[7:3] * 8'd89 + 8'd37;
always @(posedge clk) begin
	if (~m1_n & ~mreq_n & ~rd_n) pc <= a;
	rnd_old <= rnd_rd;
	if (rnd_old & ~rnd_rd) rn <= rn + 1'd1;
end
`endif

always @(posedge clk) begin
	cpu_di <= 8'hFF;
	if (iorq_n) begin
		if (~a[15] & ~a[14]) cpu_di <= rom_q;
		if (cs_ram)  cpu_di <= ram_q;
`ifdef SIM_RND
		if (rnd_rd)  cpu_di <= rnd_val;
`endif
		if (cs_code) cpu_di <= code_q;
		if (cs_col)  cpu_di <= col_q;
		if (cs_stat) cpu_di <= stat_q;
		if (cs_io & ~a[2]) case (a[1:0])
			0: cpu_di <= p1;
			1: cpu_di <= p2;
			2: cpu_di <= dsw;
			default: ;
		endcase
	end
end

// Interrupt: set when the vertical blank starts, cleared by the acknowledge.
// Watchdog: a 74LS161 counts vertical blanks and resets the CPU for the one
// frame in which it holds 15. It powers up at 15. A write to 6007 clears it.
reg  [3:0] wdog = 15;
// A pause starts and ends at this same point, so it lasts whole frames and
// the program can't tell: the game goes on exactly as it would have without.
reg        vb_old;
wire       vb_raw;
always @(posedge clk) begin
	vb_old <= vb_raw;
	if (~m1_n & ~iorq_n) int_n <= 1;
	if (vb_raw & ~vb_old) held <= pause;
	if (~pause & vb_raw & ~vb_old) begin
		int_n <= 0;
		wdog  <= wdog + 1'd1;
	end
	if (we & cs_io & (a[2:0] == 7)) wdog <= 0;
	if (reset) begin
		held  <= 0;
		int_n <= 1;
		wdog  <= 15;
	end
	if (wdog == 15) int_n <= 1;
end
assign cpu_rst_n = ~reset & (wdog != 15);

reg [8:0] scroll;
reg       flip, mute, snd_we;
reg [7:0] snd_cmd;
always @(posedge clk) begin
	snd_we <= 0;
	if (we & cs_io) case (a[2:0])
		4: {mute, flip, scroll[8]} <= cpu_do[2:0];
		5: begin snd_cmd <= cpu_do; snd_we <= 1; end
		6: scroll[7:0] <= cpu_do;
		default: ;
	endcase
	if (~cpu_rst_n) begin
		scroll  <= 0;
		flip    <= 0;
		mute    <= 0;
		snd_cmd <= 0;
	end
end

////////////////   MEMORY   ////////////////

wire [10:0] v_addr;
wire  [9:0] s_addr;
wire  [7:0] v_code, v_col, s_data, chr_q, spr_q;
wire [11:0] chr_addr, spr_addr;

wire sel_prg = rom_wr & (rom_addr[15:14] == 0);
wire sel_chr = rom_wr & (rom_addr[15:12] == 4);
wire sel_spr = rom_wr & (rom_addr[15:12] == 5);

dpram #(14) prg (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(sel_prg), .a_dout(), .b_addr(a[13:0]), .b_dout(rom_q));
dpram #(12) chr (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(sel_chr), .a_dout(), .b_addr(chr_addr), .b_dout(chr_q));
dpram #(12) spr (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(sel_spr), .a_dout(), .b_addr(spr_addr), .b_dout(spr_q));

dpram #(11) wram (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(we & cs_ram),  .a_dout(ram_q),  .b_addr(11'd0),  .b_dout());
dpram #(11) code (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(we & cs_code), .a_dout(code_q), .b_addr(v_addr), .b_dout(v_code));
dpram #(11) cola (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(we & cs_col),  .a_dout(col_q),  .b_addr(v_addr), .b_dout(v_col));
dpram #(10) stat (.clk(clk), .a_addr(a[9:0]),  .a_din(cpu_do), .a_we(we & cs_stat), .a_dout(stat_q), .b_addr(s_addr), .b_dout(s_data));

////////////////   VIDEO AND SOUND   ////////////////

video video
(
	.clk(clk), .phase(div[2:0]),
	.scroll(scroll), .flip(flip), .osd_flip(osd_flip), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter),
	.v_addr(v_addr), .v_code(v_code), .v_col(v_col), .s_addr(s_addr), .s_data(s_data),
	.chr_addr(chr_addr), .chr_q(chr_q), .spr_addr(spr_addr), .spr_q(spr_q),
	.pal_wr(rom_wr & (rom_addr[15:5] == 11'h380)), .lut_wr(rom_wr & (rom_addr[15:6] == 10'h1C4)),
	.prom_addr(rom_addr[5:0]), .prom_data(rom_data),
	.vb_raw(vb_raw), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

`ifdef NOSOUND
assign audio = 0;
assign dbg_busy = 0;
`else
sound sound
(
	.clk(clk), .reset(~cpu_rst_n), .pause(held), .mute(mute),
	.cmd(snd_cmd), .cmd_we(snd_we),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.audio(audio), .busy(dbg_busy)
);
`endif

assign dbg_a  = a;
assign dbg_do = cpu_do;
assign dbg_we = we;

endmodule
