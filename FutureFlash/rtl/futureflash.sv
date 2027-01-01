// Future Flash / Laser Base (Hoei, 1980-81), boards XBC-101 and XBC-102.
// Written from the schematics in the service manual (sheet numbers below are
// the manual's), with the interrupt enable and the protection chip from MAME.
//
// clk is twice the 16.668 MHz crystal. One character is 24 crystal clocks:
// three memory slots of 8 clocks (CPU, picture bytes 0-1, picture bytes 2-3),
// or 8 pixels of 3 clocks. The CPU runs at one sixth of the crystal.
// The processor is held until its slot at the picture memory, from the schematics (sheet 1);
// MAME does not model this.
//
// The interrupts come at the start of vertical sync and in the middle of the fixed layer, from
// the schematics (sheet 4); this differs from MAME, which has lines 0 and 128.
//
// The backdrop uses colours 16 to 31, from the schematics (sheet 6); this differs from MAME,
// which takes 0 to 15.
//
// HSET scrolls the layer by single dots, from the schematics (3J and 2K); MAME does not model
// it.
module futureflash
(
	input             clk,
	input             reset,
	input             pause,        // stops the game, not the picture
	input             mame_mode,    // simulation only: MAME's timing (no waits, interrupts at lines 0 and 128)

	// program ROM download
	input             rom_we,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	// inputs, active low as on the board
	input       [7:0] dsw,          // port 20
	input       [7:0] sw,           // port 21
	input       [1:0] tb_sx, tb_sy, // trackball step pulses [0]=player 1, [1]=player 2
	input       [1:0] tb_nx, tb_ny,
	output            tb_sel,       // 1 = board listens to player 2's ball
	output            line_tick,

	input signed [3:0] hpos, vpos,   // moves the picture right / down on a CRT
	output reg         halt,         // the game stands still

	output            ce_pix,
	output reg  [7:0] rgb,          // RRRGGGBB
	output reg        hblank, vblank,
	output reg        hsync, vsync,
	output reg  [8:0] px,           // picture position, valid outside blanking
	output reg  [7:0] py,

	output reg  [6:0] audio,        // sum of the six 4-bit sound channels, 0..90
	output reg  [4:0] sol           // coin counters and lamps
);

///////////////////////// timing (sheet 1) /////////////////////////

reg       half;                  // clk/2 = crystal
reg [4:0] t;                     // 0..23 crystal clocks in a character
`ifdef SIM_FAST
wire ce = 1'b1;                  // simulation runs on the crystal clock itself
`else
wire ce = half;
`endif
wire ce_char = ce && t == 23;
wire [2:0] pixn = (t < 3) ? 3'd0 : (t < 6) ? 3'd1 : (t < 9) ? 3'd2 : (t < 12) ? 3'd3 :
                  (t < 15) ? 3'd4 : (t < 18) ? 3'd5 : (t < 21) ? 3'd6 : 3'd7;
reg [1:0] t3;
reg [2:0] t6;
always @(posedge clk) begin
	if (reset) begin half <= 0; t <= 0; t3 <= 0; t6 <= 0; end
	else begin
		half <= ~half;
		if (ce) begin
			t  <= (t == 23) ? 5'd0 : t + 1'd1;
			t3 <= (t3 == 2) ? 2'd0 : t3 + 1'd1;
			t6 <= (t6 == 5) ? 3'd0 : t6 + 1'd1;
		end
	end
end
assign ce_pix = ce && t3 == 2;
wire ce_cpu   = ce && t6 == 0 && !halt;
wire ce_pit   = ce && (t == 11 || t == 23) && !halt;   // DC1, a quarter of the pixel clock

// A pause starts and ends at the same point of the picture (line 230, below the last line shown), so it lasts
// whole pictures: every divider is back where it was and the game goes on as if there had been no pause.
always @(posedge clk) begin
	if (reset) halt <= 0;
	else if (ce_char && line == 230 && hcc == 0) halt <= pause;
end

///////////////////////// CPU /////////////////////////

wire [15:0] A;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n;
wire wait_n, nmi_n;
reg  int_n;

T80s #(.Mode(0), .T2Write(1), .IOWait(1)) cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN(ce_cpu),
	.WAIT_n(wait_n), .INT_n(int_n), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(rfsh_n),
	.HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(A), .DI(cpu_di), .DO(cpu_do)
);

wire mem_rd = ~mreq_n & ~rd_n;
wire mem_wr = ~mreq_n & ~wr_n;
wire io_rd  = ~iorq_n & ~rd_n & m1_n;
wire io_wr  = ~iorq_n & ~wr_n;
wire intack = ~iorq_n & ~m1_n;

reg mem_rd_d, mem_wr_d, io_wr_d;
always @(posedge clk) begin mem_rd_d <= mem_rd; mem_wr_d <= mem_wr; io_wr_d <= io_wr; end
wire mem_rd_p = mem_rd & ~mem_rd_d;
wire mem_wr_p = mem_wr & ~mem_wr_d;
wire io_wr_p  = io_wr  & ~io_wr_d;

wire rsel = A[15] ^ A[14];      // 4000-BFFF, picture memory

///////////////////////// picture memory wait (sheet 1) /////////////////////////
// The CPU is held from the start of an access until the next free CPU slot.

wire  vacc = rsel & (mem_rd | mem_wr);
reg   vdone, vreq;
reg [2:0] wr_dly;
always @(posedge clk) begin
	if (reset | ~vacc) begin vdone <= 0; vreq <= 0; wr_dly <= 0; end
	else if (ce && !halt) begin
		if (mem_wr && wr_dly != 3) wr_dly <= wr_dly + 1'd1;   // write strobe comes half a cycle later
		if (t == 19) vreq <= ~vdone & (mem_rd | wr_dly == 3);
		if (t == 1 && vreq) begin vdone <= 1; vreq <= 0; end
	end
end
assign wait_n = mame_mode | ~vacc | vdone;
wire vram_we_p = rsel & (mame_mode ? mem_wr_p : (ce && t == 1 && vreq && mem_wr && !halt));

///////////////////////// ROM, work RAM /////////////////////////

wire [7:0] rom_q, ram_q;
dpram #(15) rom (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_we), .a_q(),
	.b_addr({A[15], A[13:0]}), .b_q(rom_q));
dpram #(10) ram (.clk(clk), .a_addr(A[9:0]), .a_din(cpu_do), .a_we(mem_wr_p && &A[15:10]), .a_q(ram_q),
	.b_addr(10'd0), .b_q());

///////////////////////// protection chip Z1, F800-FBFF (from MAME) /////////////////////////

reg [39:0] z;
wire z_cs = A[15:10] == 6'b111110;
always @(posedge clk) begin
	if (reset) z <= 0;
	else if (mem_rd_p && z_cs) z <= {A[9:0], z[39:10]};
end
wire [7:0] z1_q;
assign z1_q[7] = (z[36] & z[33]) ? z[31] ^ z[35] : (~z[33] & (~z[20] | ~z[36])) | (~z[36] & z[24]);
assign z1_q[6] = z[36] ? (z[33] ? z[29] : ~z[23] | z[30]) : z[33] & z[15];
assign z1_q[5] = z[36] ? ~z[33] & z[27] : z[32] | z[33];
assign z1_q[4] = z[36] ? (z[33] ? ~z[24] : ~z[35])
                       : (~z[33] ? z[4] : (~z[26] ? z[5] & z[23] : (z[23] ? z[19] : ~z[13] | z[20])));
assign z1_q[3] = z[36] ? z[33] & z[11] : (z[33] ? z[25] | ~z[31] : z[24]);
assign z1_q[2] = z[33] ? (z[36] ? z[28] : z[20]) : (z[36] ? ~z[11] : ~z[39]);
assign z1_q[1] = z[36] ? (z[23] ? (z[26] ? ~z[18] : ~z[10]) | z[33] : (z[26] ? z[1] : z[29]) & ~z[33])
                       : (z[33] ? z[7] : z[17]);
assign z1_q[0] = z[33] ? (z[36] ? z[22] : ~z[26]) : (z[36] ? z[14] : z[21]);

///////////////////////// I/O (sheets 2-4) /////////////////////////

wire [7:0] dn = ~cpu_do;         // the output latches sit on the inverted data bus
wire io_crtc = A[7:4] == 4'h0;
wire io_ctl  = A[7:4] == 4'h1;
wire io_out  = A[7:5] == 3'b001;
wire io_pit  = A[7:5] == 3'b010;
wire io_pal  = A[7:5] == 3'b100;

reg [7:0] ctl1, ctl2;            // 11J, 11F
reg [7:0] port3;                 // trackball control and sound gates
always @(posedge clk) begin
	if (reset) begin ctl1 <= 0; ctl2 <= 0; port3 <= 0; sol <= 0; end
	else if (io_wr_p) begin
		if (io_ctl && !A[0]) ctl1 <= dn;
		if (io_ctl &&  A[0]) ctl2 <= dn;
		if (io_out && A[1:0] == 0) sol   <= dn[4:0];
		if (io_out && A[1:0] == 3) port3 <= dn;
	end
end

// trackball counters
wire lvr = port3[7], lvc = port3[6];
assign tb_sel = lvr;
reg [3:0] tcx, tcy;
reg       tdx, tdy;
always @(posedge clk) begin
	if (tb_sx[lvr]) begin tcx <= tcx + 1'd1; tdx <= tb_nx[lvr]; end
	if (tb_sy[lvr]) begin tcy <= tcy + 1'd1; tdy <= tb_ny[lvr]; end
	if (lvc | reset) begin tcx <= 0; tcy <= 0; end
	if (reset) begin tdx <= 0; tdy <= 0; end
end

///////////////////////// CRT controller /////////////////////////

wire [9:0] ma;
wire [2:0] ra;
wire de, vde, vs, line_end, frame_end;
wire [8:0] line;
wire [7:0] hcc;
wire [4:0] col0;
reg        crtc_idx6;            // simulation only
reg        crtc_once;            // MAME restarts the frame only when the values change: the first time
always @(posedge clk) begin
	if (io_wr_p & io_crtc & ~A[0]) crtc_idx6 <= cpu_do == 6;
	if (reset) crtc_once <= 0;
	else if (io_wr_p & io_crtc & A[0] & crtc_idx6) crtc_once <= 1;
end
crtc crtc
(
	.clk(clk), .reset(reset), .restart(mame_mode & io_wr_p & io_crtc & A[0] & crtc_idx6 & ~crtc_once), .ce_char(ce_char),
	.cs_w(io_wr_p & io_crtc), .rs(A[0]), .din(cpu_do),
	.ma(ma), .ra(ra), .de(de), .vde(vde), .hs(), .vs(vs), .line(line), .hcc(hcc),
	.line_end(line_end), .frame_end(frame_end), .col0(col0)
);
assign line_tick = ce_char & line_end;

///////////////////////// video registers (sheet 4) /////////////////////////
// 10J/10H: new values pass while the picture is drawn and are held from the
// start of vertical sync until the next picture starts. The layer select for
// the CPU is taken straight from the first latch (see NOTES.md).

reg  vopen;
reg [7:0] v1, v2;
always @(posedge clk) begin
	if (reset) begin vopen <= 0; v1 <= 0; v2 <= 0; end
	else if (mame_mode) begin v1 <= ctl1; v2 <= ctl2; end
	else begin
		if (vs) vopen <= 0;
		else if (de) vopen <= 1;
		if (ce && t == 0 && (vopen | de)) begin v1 <= ctl1; v2 <= ctl2; end
	end
end
wire       flip = v1[7];
wire [2:0] vset = v1[5:3];
wire [2:0] hset = v1[2:0];
wire [3:0] bset = v2[7:4];
wire       scl  = v2[3];
wire       bank_scroll = ctl1[6]; // CPU sees 0 = fixed layer, 1 = scrolling layer

///////////////////////// interrupts (sheet 4) /////////////////////////

reg [12:0] fa;                   // fixed layer address, counts characters shown
reg        x_d, vs_d, mint_d;
wire       x = fa[12] ^ flip;
wire       mint = vde & (line == 0 || line == 128) & (hcc == 0);
always @(posedge clk) begin
	x_d <= x; vs_d <= vs; mint_d <= mint;
	if (reset | intack) int_n <= 1;
	if (~reset & ~halt & (mame_mode ? (mint & ~mint_d) : ((x & ~x_d) | (vs & ~vs_d)))) int_n <= 0;
end
assign nmi_n = ~(line == 240 && hcc < 8 && ctl2[0] && !halt);

///////////////////////// layer addresses /////////////////////////

always @(posedge clk) begin
	if (reset) fa <= 0;
	else if (vs) fa <= flip ? 13'h1BFF : 13'h0000;
	else if (ce_char && de) fa <= flip ? fa - 1'd1 : fa + 1'd1;
end

// Scrolling layer. When the column wraps inside a line the address has moved on
// to the next row, so one row is taken off again (12J, 12F, 11G).
wire       wrap_now = ~mame_mode & (hcc != 0) & (ma[4:0] < col0);
wire [7:0] srow = {ma[9:5], ra} + {5'd0, vset} - {4'd0, wrap_now, 3'd0};
wire [12:0] sa  = {srow, ma[4:0]} ^ {13{flip}};

///////////////////////// picture memory (sheet 5) /////////////////////////

wire        rfa = t >= 12;       // second pair of bytes
wire [13:0] va_f = {fa, rfa};
wire [13:0] va_s = {sa, rfa};
wire [13:0] ca   = {~A[14], A[13:1]};
wire  [7:0] fq0, fq1, sq0, sq1, cf0, cf1, cs0, cs1;
wire        we_f = vram_we_p & ~bank_scroll, we_s = vram_we_p & bank_scroll;

dpram #(14) vf0 (.clk(clk), .a_addr(ca), .a_din(cpu_do), .a_we(we_f & ~A[0]), .a_q(cf0), .b_addr(va_f), .b_q(fq0));
dpram #(14) vf1 (.clk(clk), .a_addr(ca), .a_din(cpu_do), .a_we(we_f &  A[0]), .a_q(cf1), .b_addr(va_f), .b_q(fq1));
dpram #(14) vs0 (.clk(clk), .a_addr(ca), .a_din(cpu_do), .a_we(we_s & ~A[0]), .a_q(cs0), .b_addr(va_s), .b_q(sq0));
dpram #(14) vs1 (.clk(clk), .a_addr(ca), .a_din(cpu_do), .a_we(we_s &  A[0]), .a_q(cs1), .b_addr(va_s), .b_q(sq1));
wire [7:0] vram_q = bank_scroll ? (A[0] ? cs1 : cs0) : (A[0] ? cf1 : cf0);

///////////////////////// pixels (sheet 6) /////////////////////////

reg [15:0] flo, slo;             // first pair of bytes
reg [31:0] fsr, ssr;             // eight 4-bit pixels, first pixel in the low nibble
reg        de1;                  // display enable, one character later
reg        edge1;                // first or last column
reg [27:0] sdly;                 // the last seven scrolling-layer pixels

function [31:0] rev(input [31:0] v);
	rev = {v[3:0], v[7:4], v[11:8], v[15:12], v[19:16], v[23:20], v[27:24], v[31:28]};
endfunction

always @(posedge clk) begin
	if (ce && t == 11) begin flo <= {fq1, fq0}; slo <= {sq1, sq0}; end
	if (ce_pix) begin
		fsr  <= fsr >> 4;
		ssr  <= ssr >> 4;
		sdly <= {sdly[23:0], ssr[3:0]};
	end
	if (ce_char) begin
		fsr   <= flip ? rev({fq1, fq0, flo}) : {fq1, fq0, flo};
		ssr   <= flip ? rev({sq1, sq0, slo}) : {sq1, sq0, slo};
		de1   <= de;
		edge1 <= hcc == 0 || hcc == 31;
	end
end

// fine horizontal scroll: register files 3J/2K delay the layer by (4 - HSET) mod 8 pixels
wire [2:0] sd   = mame_mode ? 3'd0 : 3'd4 - hset;
wire [31:0] stap = {sdly, ssr[3:0]};
wire [3:0] sp   = (scl & edge1 & ~mame_mode) ? 4'd0 : stap[{sd, 2'b00} +: 4];
wire [3:0] fp   = fsr[3:0];

// colour number: fixed layer in 0-15; scrolling layer and backdrop in 16-31
wire [4:0] pen = |fp ? {1'b0, fp} : |sp ? {1'b1, sp} : {~mame_mode, bset};

reg  [7:0] pal[0:31];
integer k;
initial for (k = 0; k < 32; k = k + 1) pal[k] = 0;
always @(posedge clk) if (io_wr_p && io_pal) pal[A[4:0]] <= cpu_do;

// picture position and sync
reg [8:0] hx;                    // 0 at the first picture pixel
reg [8:0] vy;
// A new position is taken over at one point of the visible picture, far from both sync pulses: none is cut or stretched.
reg signed [3:0] hp, vp;
always @(posedge clk) if (reset || (ce_pix && hx == 0 && vy == 100)) begin hp <= hpos; vp <= vpos; end
wire [8:0] hs_at = 9'd290 - {{4{hp[3]}}, hp, 1'b0};
wire [8:0] vs_at = 9'd248 - {{5{vp[3]}}, vp};
always @(posedge clk) begin
	if (reset) begin hx <= 0; vy <= 0; hblank <= 1; vblank <= 1; hsync <= 0; vsync <= 0; end
	else if (ce_pix) begin
		hx <= hx + 1'd1;
		if (ce_char && hcc == 0) begin hx <= 0; vy <= line; end
		rgb    <= (hx < 256 && vy < 224) ? pal[pen] : 8'd0;
		px     <= hx;
		py     <= vy[7:0];
		hblank <= hx >= 256;
		vblank <= vy >= 224;
		// sync pulses of normal width, placed so the picture is centred on a 15 kHz screen
		hsync  <= hx >= hs_at && hx < hs_at + 9'd26;
		if (hx == hs_at) vsync <= vy >= vs_at && vy < vs_at + 9'd4;
	end
end

///////////////////////// sound (sheet 2; mixer from MAME) /////////////////////////

wire [2:0] o0, o1;
pit8253 pit0 (.clk(clk), .reset(reset), .ce(ce_pit), .we(io_wr_p & io_pit & ~A[2]), .a(A[1:0]), .din(cpu_do), .out(o0));
pit8253 pit1 (.clk(clk), .reset(reset), .ce(ce_pit), .we(io_wr_p & io_pit &  A[2]), .a(A[1:0]), .din(cpu_do), .out(o1));
wire [5:0] cnt = {o1, o0};
reg  [5:0] cnt_d;
reg  [3:0] sc[0:5];
reg  [3:0] lev[0:5];
always @(posedge clk) begin
	cnt_d <= cnt;
	for (k = 0; k < 6; k = k + 1) begin
		if (reset) sc[k] <= 0;
		else if (cnt[k] & ~cnt_d[k]) sc[k] <= sc[k] + 1'd1;
		lev[k] <= {sc[k][2:0], ~cnt[k]} ^ {4{sc[k][3]}};
	end
	audio <= lev[0] + lev[1] + lev[2] + lev[3] + lev[4] + lev[5];
end

///////////////////////// CPU data in /////////////////////////

always @(*) begin
	cpu_di = 8'hFF;
	if (io_rd) begin
		if (io_out) case (A[1:0])
			0: cpu_di = dsw;
			1: cpu_di = sw;
			2: cpu_di = {mame_mode ? 6'd0 : 6'h3F, tdy, tdx};
			3: cpu_di = {tcy, tcx};
		endcase
	end
	else if (!iorq_n) cpu_di = 8'hFF;
	else if (rsel)          cpu_di = vram_q;
	else if (!A[15] || A[15:11] != 5'b11111) cpu_di = rom_q;
	else if (z_cs)          cpu_di = z1_q;
	else                    cpu_di = ram_q;
end

endmodule
