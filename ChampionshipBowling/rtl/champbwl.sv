//
// Championship Bowling (Seta / Romstar 1989), board P0-052A:
// Z80 at 4 MHz, X1-001A and X1-002A pictures, X1-010 sound, battery backed 6116.
// 48 MHz here, three times the board's crystal.
//
module champbwl
(
	input             clk,
	input             reset,
	input             pause,        // asked for
	output reg        paused = 0,   // stopped; always for whole pictures, so that the game goes on exactly where it was
	input             as_mame,      // test only: MAME's guess for the interrupts

	// program ROM, colour PROMs
	input             rom_we,       // 64 KB
	input             prom_we,      // 2 x 512
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	// battery backed RAM
	input      [10:0] nv_addr,
	input       [7:0] nv_din,
	input             nv_we,
	output      [7:0] nv_q,
	output reg        nv_changed,   // the processor stored something in the part that lasts

	// switches, 0 = closed
	input       [5:0] in1, in2,     // coin 2, coin 1, player change, start, hook left, hook right
	input       [7:0] dsw,          // switches 8-1
	input       [3:0] x1, y1, x2, y2,   // places of the two balls
	output            ball_sel,     // ball the processor looks at
	output reg        ball_clr,     // it starts counting from here
	output reg  [7:0] misc,         // coin counters, coin lockout, ROM bank, player

	// picture
	input signed [3:0] h_adj, v_adj,
	input       [1:0] shorter,      // 0 as the board, 1 15/16, 2 or 3 7/8 of the length
	output reg        ce_pix,
	output reg [14:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output            frame,        // one clock at the end of the picture
	output            line_start,
	output            over,

	// memory
	output            gfx_req,
	output     [15:0] gfx_addr,
	input             gfx_ack,
	input      [63:0] gfx_q,
	input             gfx_ok,
	output            pcm_req,
	output     [19:0] pcm_addr,
	input       [7:0] pcm_q,
	input             pcm_ok,

	output signed [15:0] left, right,
	output            snd_tick
);

////////////////////   CLOCKS, BEAM   ////////////////////

reg [2:0] sub = 0;                  // clock within a dot, 8 MHz
reg       half = 0;
reg [8:0] h = 0, v = 0;             // 512 x 272
wire      dot = sub == 5;
wire      cpu_ce = dot & half & ~paused;

always @(posedge clk) begin
	sub <= dot ? 3'd0 : sub + 1'd1;
	if (dot) begin
		half <= ~half; h <= h + 1'd1;
		if (h == 511) v <= v == 271 ? 9'd0 : v + 1'd1;
	end
end
assign line_start = sub == 0 && h == 0;
assign frame      = line_start && v == 248;
always @(posedge clk) if (reset) paused <= 0; else if (frame) paused <= pause;
wire   tick4 /* verilator public_flat_rd */ = line_start && v[5:0] == 0 && !v[8];

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq_v, irq_4 /* verilator public_flat_rd */;
wire        int_n = ~(irq_v | irq_4);
T80s cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN(cpu_ce), .WAIT_n(1'b1), .INT_n(int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.OUT0(1'b0), .A(a), .DI(din), .DO(dout)
);
wire wr = ~wr_n & ~mreq_n & cpu_ce;
wire rd = ~rd_n & ~mreq_n & cpu_ce;

wire cs_nv   = a[15:11] == 5'b10000;
wire cs_lo   = a[15:12] == 4'hA;
wire cs_hi   = a[15:12] == 4'hB;
wire cs_snd  = a[15:13] == 3'b110;
wire cs_y    = a[15:10] == 6'b111000 && a[9:8] != 3;
wire cs_ctl  = a[15:8] == 8'hE3;
wire cs_bg   = a == 16'hE800;
wire cs_io   = a[15:3] == 13'h1E00; // F000-F007

wire [7:0] rom_q, ram_q, lo_q, hi_q, y_q, snd_q;
wire [15:0] ra = {a[14] ? misc[5:4] : 2'd0, a[13:0]};
dpram #(16) rom (.clk(clk), .a_addr(rom_we ? rom_addr : ra), .a_din(rom_data), .a_we(rom_we), .a_q(rom_q), .b_addr(16'd0), .b_din(8'd0), .b_we(1'b0), .b_q());
dpram #(11) nvram (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(wr & cs_nv), .a_q(ram_q),
	.b_addr(nv_addr), .b_din(nv_din), .b_we(nv_we), .b_q(nv_q));
always @(posedge clk) nv_changed <= wr & cs_nv & ~a[10] & dout != ram_q;

// Two interrupts share the line; F002 tells which: bit 6 = 4 ms, bit 7 = 16 ms (picture), 0 = waiting.
// Writing F002 and F004 ends them.
always @(posedge clk) begin
	if (as_mame) begin
		irq_4 <= 0;
		if (~iorq_n & ~m1_n) irq_v <= 0;
	end else begin
		if (wr & cs_io & a[2:0] == 2) irq_4 <= 0;
		if (wr & cs_io & a[2:0] == 4) irq_v <= 0;
		if (tick4 & ~paused) irq_4 <= 1;
	end
	if (frame & ~paused) irq_v <= 1;
	if (reset) begin irq_v <= 0; irq_4 <= 0; end
end

always @(posedge clk) begin
	ball_clr <= rd & cs_io & a[2:0] == 4;
	if (wr & cs_io & a[2:0] == 0) misc <= dout;
	if (reset) misc <= 0;
end
assign ball_sel = misc[7];

reg [3:0] x1z, y1z, x2z, y2z;
always @(posedge clk) begin
	if (ball_clr & ~ball_sel) begin x1z <= x1; y1z <= y1; end
	if (ball_clr &  ball_sel) begin x2z <= x2; y2z <= y2; end
	if (reset) {x1z, y1z, x2z, y2z} <= 0;
end
wire [3:0] dx = ball_sel ? x2 - x2z : x1 - x1z;
wire [3:0] dy = ball_sel ? y2 - y2z : y1 - y1z;

always @(posedge clk) begin
	din <= 8'h00;
	if (~a[15])      din <= rom_q;
	else if (cs_nv)  din <= ram_q;
	else if (cs_lo)  din <= lo_q;
	else if (cs_hi)  din <= hi_q;
	else if (cs_snd) din <= snd_q;
	else if (cs_y)   din <= y_q;
	else if (cs_io) case (a[2:0])
		0: din <= {dx, dy};
		2: din <= {as_mame ? 2'b00 : {~irq_v, ~irq_4}, ball_sel ? in2 : in1};
		4: din <= 8'hFF;
		6: din <= {4'hF, dsw[3:0]};
		7: din <= {4'hF, dsw[7:4]};
		default: ;
	endcase
end

////////////////////   PICTURE   ////////////////////

wire [8:0] pen;
wire [8:0] vn = v == 271 ? 9'd0 : v + 1'd1;
x1_001 video
(
	.clk(clk), .reset(reset),
	.addr(a[11:0]), .din(dout), .we_lo(wr & cs_lo), .we_hi(wr & cs_hi), .we_y(wr & cs_y), .we_ctl(wr & cs_ctl), .we_bg(wr & cs_bg),
	.q_lo(lo_q), .q_hi(hi_q), .q_y(y_q),
	.line(line_start), .next(vn[7:0]), .next_on(vn >= 8 && vn < 248), .sub(n), .h(x), .buf_show(v[0]), .pen(pen),
	.gfx_req(gfx_req), .gfx_addr(gfx_addr), .gfx_ack(gfx_ack), .gfx_q(gfx_q), .gfx_ok(gfx_ok), .over(over)
);

wire [15:0] col;
dpram #(9) prom_hi (.clk(clk), .a_addr(rom_addr[8:0]), .a_din(rom_data), .a_we(prom_we & ~rom_addr[9]), .a_q(), .b_addr(pen), .b_din(8'd0), .b_we(1'b0), .b_q(col[15:8]));
dpram #(9) prom_lo (.clk(clk), .a_addr(rom_addr[8:0]), .a_din(rom_data), .a_we(prom_we &  rom_addr[9]), .a_q(), .b_addr(pen), .b_din(8'd0), .b_we(1'b0), .b_q(col[7:0]));

// New menu settings are taken at one place: after the last line of the picture, after its line pulse and before any
// picture pulse, so every sync pulse stays whole. A new position moves one step per picture.
wire take = dot && h == 505 && v == 247;
reg signed [3:0] h_now /* verilator public_flat_rd */ = 0, v_now = 0;
reg        [1:0] mode = 0;
always @(posedge clk) if (take) begin
	mode <= shorter;
	if (h_now != h_adj) h_now <= h_now < h_adj ? h_now + 4'sd1 : h_now - 4'sd1;
	if (v_now != v_adj) v_now <= v_now < v_adj ? v_now + 4'sd1 : v_now - 4'sd1;
end
wire [8:0] hs_at = 9'd412 - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_at = 9'd256 - {{5{v_now[3]}}, v_now};

// The dots of a line have their own counter x. As on the board it is h. "Shorter Picture" is not on the board: the
// 384 dots are sent in 15/16 (360) or 7/8 (336) of the time, in the middle of their old place, by making some of them
// 5 clocks long instead of 6. Places 384 to 511 follow, not shown, because the line buffer is cleared with them.
// Sync, processor and interrupts only know h and v.
reg  [8:0] x = 0;
reg  [2:0] n = 0;                   // clock within dot x
reg        run = 1;
wire       shown = run && x < 384;
wire       five  = shown && (mode[1] ? x[1:0] != 0 : mode[0] && (x[2:0] == 1 || x[2:0] == 4 || x[2:0] == 6));
wire       last  = n == (five ? 3'd4 : 3'd5);
wire       start = dot && h == (mode[1] ? 9'd23 : mode[0] ? 9'd11 : 9'd511);
wire       pix   = shown ? last : dot;
always @(posedge clk) begin
	if (run) begin
		n <= last ? 3'd0 : n + 1'd1;
		if (last) begin x <= x + 1'd1; if (&x) run <= 0; end
	end
	if (start) begin run <= 1; x <= 0; n <= 0; end
end

always @(posedge clk) begin
	ce_pix <= pix;
	if (pix) begin
		hblank <= ~shown;
		vblank <= v < 8 || v >= 248;
		rgb    <= (!shown || v < 8 || v >= 248) ? 15'd0 : col[14:0];
	end
	if (dot) begin
		hsync  <= h >= hs_at && h < hs_at + 9'd38;
		if (h == hs_at) vsync <= v >= vs_at && v < vs_at + 9'd3;
	end
end

////////////////////   SOUND   ////////////////////

x1_010 sound
(
	.clk(clk), .reset(reset), .pause(paused),
	.addr(a[12:0]), .din(dout), .we(wr & cs_snd), .q(snd_q),
	.rom_req(pcm_req), .rom_addr(pcm_addr), .rom_q(pcm_q), .rom_ok(pcm_ok),
	.left(left), .right(right), .tick(snd_tick)
);

endmodule
