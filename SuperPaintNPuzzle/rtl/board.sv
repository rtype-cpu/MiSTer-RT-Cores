//
// Super Paint 'N Puzzle: the "Video Puzzle V1.0" board of Green Concepts International, 1994.
// 80286, 64 KB of memory kept by a battery, 64 KB of picture memory, 6845, HM86171, 8254, 8259, 8250, 8-bit DAC.
// One clock of 55 MHz (twice the crystal of the board).
//
module board
(
	input             clk,
	input             reset,
	input             pause,        // taken at the end of the last visible line
	output reg        paused = 0,
	input             sd_hold,      // the clock is not steady yet
	input             as_mame,      // wiring of the timers as in MAME 0.289, for comparisons only

	// ROMs: 00000 program (u8, u7), 10000 pictures and sounds (u6, u5)
	input             ld_wr,
	input      [19:0] ld_a,
	input       [7:0] ld_d,
	output reg        ld_wait = 0,

	// what the battery keeps: 96 bytes from 7090
	input             nv_we,
	input       [6:0] nv_a,
	input       [7:0] nv_d,
	output reg  [7:0] nv_q,
	output reg        nv_write,     // the program changed one of them

	// buttons, 1 = pressed
	input       [7:0] in0,          // tan, brown, light green, light blue, pink, 2, 1, service
	input       [7:0] in1,          // white, yellow, green, blue, red, 2, 1, coin 1
	input       [7:0] in2,
	input             coin2,
	output reg  [7:0] ticket,       // port 306: ticket and card dispenser

	input             spk_on,       // loudspeaker tones
	input             press,        // finger on the glass
	input       [9:0] touch_x, touch_y,

	input             flip,
	input       [3:0] h_adj, v_adj,
	input             ptr_on,
	input       [7:0] ptr_x,
	input       [8:0] ptr_y,
	input      [23:0] ptr_rgb,
	output     [23:0] cur_rgb,      // colour that the player has chosen, see video.sv
	output            cur_wr, cur_on,

	output            ce_pix, hblank, vblank, hsync, vsync,
	output     [23:0] rgb,
	output            frame, line,
	output reg signed [15:0] audio,

	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	inout      [15:0] SDRAM_DQ,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE,
	output            ready
`ifdef VERILATOR
`ifndef CCLK
	, input cclk
`endif
`endif
`ifdef REPLAY
	, input rp_intr, rp_nmi, input [31:0] rp_at, input [7:0] rp_q, rp_vec
`endif
);

////////////////////   CLOCKS   ////////////////////

// Everything but the raster stops in a pause. It starts and ends at the same place of the picture, and all dividers
// below come out even in one picture, so the game cannot tell.
reg        run = 1;
always @(posedge clk) begin
	if (frame) run <= ~pause;
	if (reset) run <= 1;
	paused <= ~run;
end

// processor: 27.5 MHz / 2 = 13.75 MHz
reg  [1:0] d4 = 0;
always @(posedge clk) d4 <= frame ? 2'd0 : d4 + 1'd1;
`ifdef CE1
localparam [1:0] CM = 0;
`elsif CE4
localparam [1:0] CM = 3;
`else
localparam [1:0] CM = 1;            // its logic takes one step every two clocks, the clock input of the chip (27.5 MHz)
`endif
wire       cpu_ce   = run & (d4 & CM) == 0;

// timers and serial port: 1.8432 MHz = 55 MHz * 1152 / 34375
reg [15:0] acc = 0;
reg        tick = 0;
always @(posedge clk) begin
	if (run) begin
		tick <= 0;
		if (acc >= 16'd33223) begin acc <= acc - 16'd33223; tick <= 1; end
		else acc <= acc + 16'd1152;
	end
end
wire t_tick = tick & run;

////////////////////   PROCESSOR   ////////////////////

wire [23:0] addr;
wire [15:0] cdo;
wire  [1:0] cbe;
wire        valid, write, io, inta, retired;
reg  [15:0] dq;
reg   [2:0] st = 0;
wire        intr;
reg         nmi;
`ifdef REPLAY
// interrupts are taken after the same number of instructions as in MAME
reg [31:0] rp_n = 0;
always @(posedge clk) if (reset) rp_n <= 0; else if (cpu_ce & retired) rp_n <= rp_n + 1'd1;
wire rp_now = cpu.cpu.profile_retire_fire & ~cpu.cpu.event_active ? rp_n + retired + 1'd1 == rp_at : ~cpu.cpu.profile_active & ~retired & rp_n == rp_at;
`endif
`ifdef CCLK
wire c_clk = `CCLK;                // the same for a simulation of the top file
`elsif VERILATOR
wire c_clk = cclk;                 // simulation: clocks that change nothing in the processor are left out
`else
wire c_clk = clk;
`endif
// Everything that goes into the processor changes only when it takes a step, so its long paths have two clocks.
reg        c_reset = 1, c_tick = 1, c_rdy = 0;
reg [15:0] c_din;
always @(posedge clk) if (cpu_ce) begin
`ifdef REPLAY
	c_tick <= 1;
`else
	c_tick <= d4 == 2;          // the step after this one is the first of a clock of the processor
`endif
	c_reset <= reset; c_rdy <= st == 5 & ~c_rdy; c_din <= dq;
end
`ifdef REPLAY
reg  rp_hold = 0;                  // one edge for each NMI: the line stays up until the processor takes it
always @(posedge clk) if (reset) rp_hold <= 0; else if (cpu_ce) rp_hold <= c_nmi & ~cpu.cpu.event_active;
wire c_intr = rp_intr & rp_now, c_nmi = rp_nmi & rp_now | rp_hold;
`else
reg c_intr = 0, c_nmi = 0;
always @(posedge clk) if (cpu_ce) begin c_intr <= intr; c_nmi <= nmi; end
`endif
cpu286 cpu
(
	.clk(c_clk), .ce(cpu_ce), .reset(c_reset), .tick(c_tick),
	.addr(addr), .din(c_din), .dout(cdo), .be(cbe), .valid(valid), .write(write), .io(io), .inta(inta), .ready(c_rdy),
	.intr(c_intr), .nmi(c_nmi), .retired(retired)
);

// Every bus cycle: the address is taken, then the access, the answer, ready.
reg [19:0] a;
reg [15:0] wd;
reg  [1:0] be;
reg        wr, is_io, is_ack, is_ram, is_vram, is_font, is_rom;
reg  [2:0] bank = 0;
wire       go  = run & st == 1;
wire       hit0, hit1;
reg  [4:0] wait_n = 0;             // clocks until the words of the last read are here
reg        pre = 0;                // these words are for later
reg        have = 0, have_n = 0;
reg [15:0] lt, lt_n;               // place of the 8 bytes that are here, and of the next 8
reg [63:0] ln, ln_n;
wire [63:0] sq;
wire [15:0] lw = {bank, a[15:3]};
assign hit0 = have & lt == lw, hit1 = have_n & lt_n == lw;
reg         rd_req = 0;
reg  [15:0] rd_a;
wire  [7:0] io_q;
wire [15:0] ram_q, vram_q, rom_q;

always @(posedge clk) begin
	rd_req <= 0;
	if (run) begin
		if (wait_n != 0) begin
			wait_n <= wait_n - 1'd1;
			if (wait_n == 1) begin
				if (pre) begin ln_n <= sq; lt_n <= rd_a; have_n <= 1; end
				else begin ln <= sq; lt <= rd_a; have <= 1; have_n <= 0; end
			end
		end
		case (st)
			0: if (valid & cpu_ce & ~c_rdy) begin
				a <= addr[19:0]; wd <= cdo; be <= cbe; wr <= write; is_io <= io; is_ack <= inta;
				is_ram  <= ~io & ~inta & addr[23:16] == 8'h00;
				is_vram <= ~io & ~inta & addr[23:16] == 8'h0D;
				is_font <= ~io & ~inta & addr[23:16] == 8'h0E;
				is_rom  <= ~io & ~inta & (addr[23:16] == 8'h0F || addr[23:16] == 8'hFF);
				st <= 1;
			end
			1: begin
`ifdef REPLAY
				dq <= is_ack ? {8'd0, rp_vec} : {8'd0, rp_q};
`else
				dq <= is_ack ? {8'd0, vector} : {8'd0, io_q};
`endif
				st <= is_font & ~wr ? 3'd3 : is_ram | is_vram | is_rom ? 3'd2 : 3'd5;
			end
			2: begin dq <= is_ram ? ram_q : is_vram ? vram_q : rom_q; st <= 5; end
			3: if (hit0) begin
				dq <= ln[{a[2:1], 4'd0} +: 16]; st <= 5;
				// the program reads pictures and sounds in one direction, so the next 8 bytes are fetched ahead
				if (~have_n & wait_n == 0) begin rd_req <= 1; rd_a <= lt + 1'd1; pre <= 1; wait_n <= 5'd19; end
			end
			else if (hit1) begin ln <= ln_n; lt <= lt_n; have_n <= 0; end
			else if (wait_n == 0) begin rd_req <= 1; rd_a <= lw; pre <= 0; wait_n <= 5'd19; have <= 0; have_n <= 0; end
			default: if (cpu_ce & c_rdy) st <= 0;
		endcase
	end
	if (reset) begin st <= 0; have <= 0; have_n <= 0; wait_n <= 0; end
end

////////////////////   MEMORY   ////////////////////

wire [1:0] we = {2{go & wr}} & be;
wire       nvl = nv_we & reset;     // the saved bytes come in while the board is held in reset
wire [6:0] nv_o = nv_a + 7'h10;
ram16_1p ram
(
	.clk(clk), .addr(nvl ? {9'h0E1, nv_o[6:1]} : a[15:1]), .din(nvl ? {2{nv_d}} : wd),
	.we(nvl ? {nv_a[0], ~nv_a[0]} : we & {2{is_ram}}), .q(ram_q)
);

wire [14:0] vaddr;
wire [15:0] vdata;
ram16 vram (.clk(clk), .a_addr(a[15:1]), .a_din(wd), .a_we(we & {2{is_vram}}), .a_q(vram_q), .b_addr(vaddr), .b_q(vdata));

wire       ld_rom = ld_wr & ld_a[19:16] == 0;
ram16_1p rom (.clk(clk), .addr(reset ? ld_a[15:1] : a[15:1]), .din({2{ld_d}}), .we({ld_rom & ld_a[0], ld_rom & ~ld_a[0]}), .q(rom_q));

// A copy of the bytes that the battery keeps, for the card. In registers, so that both sides may meet.
reg [7:0] nv[0:95];
wire      nv_cpu = go & wr & is_ram & a[15:7] == 9'h0E1 & a[6:0] >= 7'h10 & a[6:0] < 7'h70;
wire [5:0] nv_w = a[6:1] - 6'd8;
always @(posedge clk) begin
	// the program writes some of them all the time; only another value counts
	nv_write <= nv_cpu & ((be[0] & nv[{nv_w, 1'b0}] != wd[7:0]) | (be[1] & nv[{nv_w, 1'b1}] != wd[15:8]));
	if (nv_cpu) begin
		if (be[0]) nv[{nv_w, 1'b0}] <= wd[7:0];
		if (be[1]) nv[{nv_w, 1'b1}] <= wd[15:8];
	end
	else if (nvl && nv_a < 96) nv[nv_a] <= nv_d;
	nv_q <= nv_a < 96 ? nv[nv_a] : 8'h00;
end

// SDRAM: reads of the processor, writes of the loader
wire sd_busy;
reg  sd_wr = 0;
reg  [19:0] sd_a;
reg   [7:0] sd_d;
reg   [1:0] ld_t = 0;
always @(posedge clk) begin
	sd_wr <= 0;
	if (ld_wr & ld_a[19:16] != 0) begin ld_wait <= 1; ld_t <= 0; sd_a <= ld_a - 20'h10000; sd_d <= ld_d; end
	else if (ld_wait) begin
		if (ld_t == 0) begin if (~sd_busy) begin sd_wr <= 1; ld_t <= 1; end end
		else if (ld_t != 3) ld_t <= ld_t + 1'd1;
		else if (~sd_busy) ld_wait <= 0;
	end
end
sdram sdram
(
	.clk(clk), .hold(sd_hold), .rd(rd_req), .wr(sd_wr), .addr(ld_wait ? {5'd0, sd_a} : {6'd0, rd_a, 3'd0}), .din(sd_d), .q(sq), .busy(sd_busy), .ready(ready),
	.SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQ(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

////////////////////   PORTS   ////////////////////

// All of them are at even addresses from 300 to 34F.
wire       pgo = go & is_io & be[0] & a[15:7] == 9'd6;
wire       io3 = a[15:7] == 9'd6;
wire       p30 = pgo & a[6:4] == 0;
wire [7:0] pic_q, pit_q, uart_q, vector;
wire [2:0] pit_o;
wire       uart_irq;
reg  [3:0] ctl = 0;                 // port 304: 0 samples run, 1 loudspeaker tone, 3 picture bank (not used by the game)
reg  [7:0] smp = 8'h80;

assign io_q = ~io3 ? 8'h00 :
              a[6:1] == 6'h00 ? ~in0 :
              a[6:1] == 6'h01 ? ~in1 :
              a[6:1] == 6'h06 ? ~in2 :
              a[6:2] == 5'h05 ? pic_q :
              a[6:3] == 4'h5  ? pit_q :
              a[6:4] == 3'h4  ? uart_q : 8'h00;

always @(posedge clk) begin
	if (p30 & wr) case (a[3:1])
		2: ctl    <= wd[3:0];
		3: ticket <= wd[7:0];
		4: bank   <= wd[2:0];
		7: smp    <= wd[7:0];
		default: ;
	endcase
	if (reset) begin ctl <= 0; ticket <= 0; bank <= 0; smp <= 8'h80; end
end

`ifndef REPLAY                       // the comparison by instructions has the answers of these from MAME
pic8259 pic
(
	.clk(clk), .ce(run), .reset(reset), .sel(pgo & a[6:2] == 5'h05), .we(wr), .a0(a[1]), .din(wd[7:0]), .dout(pic_q),
	// timer 0; coins; touch panel. MAME puts the vertical sync on line 0.
	.ir({3'b000, uart_irq, ~coin2, ~in1[0], 1'b0, as_mame ? m_vs : pit_o[0]}),
	.intr(intr), .ack(go & is_ack), .vector(vector)
);

reg m_tick = 0, m_vs = 0;           // MAME: 27.5 MHz for the timers
always @(posedge clk) begin
	m_tick <= run & ~m_tick;
	if (line & run) m_vs <= m_v >= 9'd223 && m_v < 9'd239;
end
reg [8:0] m_v = 0;
always @(posedge clk) if (frame) m_v <= 9'd200; else if (line) m_v <= m_v == 259 ? 9'd0 : m_v + 1'd1;

pit8254 pit
(
	.clk(clk), .ce(run), .reset(reset), .tick(as_mame ? m_tick & run : t_tick), .sel(pgo & a[6:3] == 4'h5), .we(wr), .a(a[2:1]),
	.din(wd[7:0]), .dout(pit_q), .out(pit_o)
);
// counter 1 gives the clock of the samples (MAME: counter 2)
always @(posedge clk) if (run) nmi <= ctl[0] & (as_mame ? pit_o[2] : pit_o[1]);

wire       tx_v, rx_v;
wire [7:0] tx_d, rx_d;
uart8250 uart
(
	.clk(clk), .ce(run), .reset(reset), .tick(t_tick), .sel(pgo & a[6:4] == 3'h4), .we(wr), .a(a[3:1]), .din(wd[7:0]), .dout(uart_q),
	.irq(uart_irq), .tx_v(tx_v), .tx_d(tx_d), .rx_v(rx_v), .rx_d(rx_d)
);
touch touch
(
	.clk(clk), .ce(run), .reset(reset), .tick(t_tick), .rx_v(tx_v), .rx_d(tx_d), .tx_v(rx_v), .tx_d(rx_d),
	.press(press), .x(touch_x), .y(touch_y)
);
`endif

////////////////////   PICTURE AND SOUND   ////////////////////

video video
(
	.clk(clk), .reset(reset), .ce_pix(ce_pix), .frame(frame), .line(line), .vaddr(vaddr), .vdata(vdata),
	.dac_sel(pgo & wr & a[6:3] == 4'h4), .dac_a(a[3:1]), .dac_d(wd[7:0]),
	.flip(flip), .h_adj(h_adj), .v_adj(v_adj), .ptr_on(ptr_on), .ptr_x(ptr_x), .ptr_y(ptr_y), .ptr_rgb(ptr_rgb), .ptr_down(press),
	.cur_rgb(cur_rgb), .cur_wr(cur_wr), .cur_on(cur_on),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .rgb(rgb)
);

// samples, and the tone of counter 2 like the loudspeaker of a PC
wire signed [15:0] s_smp = {{2{~smp[7]}}, smp[6:0], 7'd0};
wire signed [15:0] s_spk = ctl[1] & spk_on ? (pit_o[2] ? 16'sd3000 : -16'sd3000) : 16'sd0;
always @(posedge clk) audio <= s_smp + s_spk;
endmodule
