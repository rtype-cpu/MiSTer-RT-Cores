//============================================================================
//  Grand Champion (Taito, 1981): sound board, pages 49 to 53
//
//  A Z80 at 3 MHz, three AY-3-8910 at 1.5 MHz, an 8-bit converter with a volume
//  on the ports of the first AY, and the engine sound (engine.sv). The board has a
//  6 MHz crystal of its own: 6 / 49.152 = 125 / 1024 of the clock used here.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Each access to a sound chip has one wait state, from the schematics (page 49, 7A); MAME does
// not model it.
module sound
(
	input                    clk,
`ifdef VERILATOR
	input                    cpu_clk,
	input                    bus_clk,
	input                    aud_clk,
	output                   cpu_go,
`endif
	input                    rst_n,
	input                    run,
	input                    mame,      // simulation only: no wait states
	input              [1:0] skip,      // simulation only, see board.sv

	input                    rom_wr,    // 08000-09FFF
	input             [16:0] rom_addr,
	input              [7:0] rom_data,

	input                    cmd_wr,
	input              [7:0] cmd,
	input              [7:0] port_c,    // engine, from the second processor
	input              [7:0] port_d,
	input                    port_e,    // 0 = silent
	input              [1:0] trim,      // engine volume, a trimmer on the board
	input                    dark,      // the last amplifier with 390 ohm, see below

	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks
reg  [9:0] acc = 0;
reg        tick = 0, half = 0;                               // 6 MHz
always @(posedge clk) begin
	if (run) {tick, acc} <= acc + 10'd125 + (skip[1] ? 10'd250 : 10'd0); else tick <= 0;
	if (tick) half <= ~half;
end
`ifndef VERILATOR
wire cen_p = tick & half;
wire cen_n = tick & ~half;
wire cpu_clk = clk, bus_clk = clk, aud_clk = clk;
`else
reg  cen_p, cen_n;
always @(posedge bus_clk) begin cen_p <= half; cen_n <= ~half; end
assign cpu_go = tick;
`endif

reg  [1:0] ay_div = 0;
wire       ay_cen = tick & (ay_div == 2'd3);                  // 1.5 MHz
reg  [1:0] ce_div = 0;
reg        ce = 0;                                            // 375 kHz
always @(posedge clk) begin
	if (tick) ay_div <= ay_div + 1'd1;
	if (ay_cen) ce_div <= ce_div + 1'd1;
	ce <= ay_cen & (&ce_div);
end

// ---------------------------------------------------------------- processor
wire [15:0] a;
wire  [7:0] d;
reg   [7:0] di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;
wire        nmi;
reg         wait_n = 1;
reg         cpu_rst_n = 0, int_n = 1, nmi_n = 1;
always @(posedge bus_clk) begin cpu_rst_n <= rst_n; int_n <= ~irq; nmi_n <= ~nmi; end

T80pa cpu
(
	.RESET_n(cpu_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(wait_n), .INT_n(int_n), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(di), .DO(d),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire sel_ram = (a[15:10] == 6'b010000);                       // 4000-43FF
wire sel_ay  = (a[15:11] == 5'b01001);                        // 4800-4FFF
wire sel_cmd = (a[15:11] == 5'b01010);                        // 5000-57FF
wire mem_rd  = ~mreq_n & ~rd_n;
wire mem_wr  = ~mreq_n & ~wr_n;
reg  wr_old = 0;
wire swr = mem_wr & ~wr_old;
always @(posedge clk) wr_old <= mem_wr;

// Page 49, 7A: each access to an AY takes one clock more. Not in MAME.
reg  waited = 0;
always @(posedge clk) if (tick & ~half) waited <= sel_ay & ~mreq_n;
always @(posedge bus_clk) wait_n <= mame | ~(sel_ay & ~mreq_n & ~waited);

// 1.5 MHz / 16 / 16 / 10 / 16 = 36.6 Hz, cleared by the acknowledge
reg [15:0] irq_cnt = 0;
always @(posedge clk) begin
	if (ay_cen) begin
		irq_cnt <= (irq_cnt == 16'd40959) ? 16'd0 : irq_cnt + 1'd1;
		if (irq_cnt == 16'd40959) irq <= 1;
	end
	if (~m1_n & ~iorq_n) irq <= 0;
	if (!rst_n) begin irq <= 0; irq_cnt <= 0; end
end

// Command from the game. Reading it clears the mark, writing to 5000 clears its bit 7.
reg [7:0] latch = 0;
reg       pending = 0;
wire [7:0] ay_a[3], ay_b[3], ay_q[3];
wire [9:0] ay_s[3];
always @(posedge clk) begin
	if (swr && sel_cmd && a[1:0] == 2'd0) latch[7] <= 0;
	if (mem_rd && sel_cmd && a[1:0] == 2'd0) pending <= 0;
	if (cmd_wr) begin latch <= cmd; pending <= 1; end
	if (!rst_n) begin latch <= 0; pending <= 0; end
end
// Port B0 of the third AY holds the NMI back. The pins are inputs, high, after a reset.
assign nmi = pending & ~ay_b[2][0];

wire [7:0] rom_q, ram_q;
dpram #(13) rom (.clk(clk), .b_clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:13] == 4'd4)), .a_dout(), .b_addr(a[12:0]), .b_dout(rom_q));
dpram #(10) ram (.clk(clk), .b_clk(clk), .a_addr(a[9:0]), .a_din(d), .a_we(swr & sel_ram), .a_dout(ram_q), .b_addr(10'd0), .b_dout());

always @(posedge bus_clk)
	di <= !iorq_n ? 8'hFF :
	      (a[15:13] == 3'd0) ? rom_q :
	      sel_ram ? ram_q :
	      sel_ay  ? (a[0] ? ay_q[a[2] ? 2 : a[1] ? 1 : 0] : 8'hFF) :
	      sel_cmd ? (a[1:0] == 2'd0 ? latch : a[1:0] == 2'd1 ? {4'd0, pending, 3'b011} : 8'hFF) :
	      mame ? 8'h00 : 8'hFF;

// ---------------------------------------------------------------- three AY-3-8910
wire [2:0] ay_sel = {sel_ay & a[2], sel_ay & ~a[2] & a[1], sel_ay & ~a[2] & ~a[1]};
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : ay
	wire [7:0] pa, pb; wire oa, ob;
	jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) chip
	(
		.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
		.bdir(mem_wr & ay_sel[i]), .bc1(ay_sel[i] & (mem_wr ? ~a[0] : mem_rd & a[0])), .din(d),
		.sel(1'b1), .dout(ay_q[i]), .sound(ay_s[i]), .A(), .B(), .C(), .sample(),
		.IOA_in(8'hFF), .IOA_out(pa), .IOA_oe(oa),
		.IOB_in(8'hFF), .IOB_out(pb), .IOB_oe(ob)
	);
	assign ay_a[i] = oa ? pa : 8'hFF;
	assign ay_b[i] = ob ? pb : 8'hFF;
end endgenerate

// ---------------------------------------------------------------- the analog part, page 50 and 52
// Volts with 12 bits after the point. Each amplifier (LM3900 at 5 V) gives at most
// 1.8 V up or down from its middle. An AY voice is taken as 1 V at full volume.
//   AY 1 and 2:  1 kOhm, then 1 MOhm / 480 kOhm = 2.1
//   AY 3:        0.1 uF, 180 / 30 kOhm = 6, two capacitors that its port A switches in
//                to take away the high tones, then 1 MOhm / 120 kOhm = 8.3
//   converter:   5 V, 1 / 2.2 MOhm, low pass at 3.7 kHz, volume, 1 MOhm / 390 kOhm = 2.6
// The volume: 3.9 kOhm against the resistors that port B of AY 1 switches to ground,
// 680, 330, 150, 82, 39, 20, 10 and 4.7 kOhm, and 3.3 kOhm from port A7 of AY 3.

function signed [15:0] clip(input signed [23:0] v);
	clip = (v > 24'sd7373) ? 16'sd7373 : (v < -24'sd7373) ? -16'sd7373 : v[15:0];
endfunction

reg [8:0] volume[0:511];
integer k;
initial for (k = 0; k < 512; k = k + 1)
	volume[k] = 262144 / (1024 + (k[0] ? 6 : 0) + (k[1] ? 12 : 0) + (k[2] ? 27 : 0) + (k[3] ? 49 : 0) + (k[4] ? 102 : 0) + (k[5] ? 200 : 0)
	                           + (k[6] ? 399 : 0) + (k[7] ? 850 : 0) + (k[8] ? 1210 : 0));
reg [8:0] vol = 0;
always @(posedge aud_clk) vol <= volume[{ay_a[2][7], ay_b[0]}];

reg  signed [15:0] s1, s2, s3, s4, s3f;
reg  signed [31:0] dc1 = 0, dc2 = 0, dc3 = 0, dc4 = 0;        // 16 bits more
wire signed [15:0] in1 = $signed({1'b0, ay_s[0], 5'd0});
wire signed [15:0] in2 = $signed({1'b0, ay_s[1], 5'd0});
wire signed [15:0] in3 = $signed({2'b0, ay_s[2], 4'd0});
wire signed [16:0] ac1 = in1 - $signed(dc1[31:16]);
wire signed [16:0] ac2 = in2 - $signed(dc2[31:16]);
wire signed [16:0] ac3 = in3 - $signed(dc3[31:16]);

// low pass of the converter
wire signed [15:0] dac = ($signed({1'b0, ay_a[0]}) - 16'sd128) * 16'sd36;
reg  signed [23:0] lp = 0, bp = 0;                            // 8 bits more
wire signed [23:0] hp = {dac, 8'd0} - lp - bp - (bp >>> 1);
reg  signed [25:0] dac_v;
wire signed [23:0] dac_g = (dac_v >>> 8) * 24'sd21 >>> 3;
wire signed [23:0] ac4 = dac_g - $signed({{8{dc4[31]}}, dc4[31:16]});

// AY 3: 0.47 uF and 1 uF against 23 kOhm are 15, 7 and 5 Hz
reg  signed [33:0] dull = 0;
wire signed [17:0] ay3x6 = (ac3 <<< 2) + (ac3 <<< 1);
wire signed [17:0] dif3  = ay3x6 - $signed(dull[33:16]);
wire signed [17:0] ay3f  = (ay_a[2][1:0] != 0) ? $signed(dull[33:16]) : ay3x6;

wire signed [17:0] eng;
engine engine (.clk(aud_clk), .ce(ce), .rst_n(rst_n), .port_c(port_c), .port_d(port_d), .out(eng));

// The four sources weigh the same. The engine sound has trimmers on the board, so
// its share is a choice.
reg signed [19:0] eng_t, sum;

// The filters behind the sum follow the schematic (page 52); MAME does not model them. 10K and 10K to the power amplifier, with 0.1 uF and 2K to
// ground at its input. High tones come out 21 dB below the low ones, from 72 Hz to 800 Hz
// it falls. Before that sits an LM3900 with 1M from output to input and beside it 0.01 uF
// in series with a resistor that the drawing gives as 390 ohm. With 390 ohm the stage
// takes away another 6 dB for each octave above 16 Hz; with 390K it would be flat. The
// drawing and the parts list don't settle it, so "Sound Tone: Darker" has the 390 ohm.
// The level afterwards is the volume pot's, so it is chosen: as loud as fits without cutting off a race.
// Everything below 20 Hz goes first, as at the capacitors in front of a loudspeaker: a third of the sum's energy lies there.
reg  signed [35:0] low0 = 0;
wire signed [20:0] gap0  = sum - 20'(low0 >>> 16);
wire signed [19:0] sum_ac = gap0 > 21'sd524287 ? 20'sd524287 : gap0 < -21'sd524288 ? -20'sd524288 : gap0[19:0];
reg  signed [35:0] low1 = 0, low2 = 0;                        // 16 bits more
wire signed [19:0] deep  = 20'(low1 >>> 16);
wire signed [19:0] stage = !dark ? sum_ac : deep > 20'sd43600 ? 20'sd523200 : deep < -20'sd43600 ? -20'sd523200 : 20'(deep * 20'sd12);
wire signed [20:0] gap1  = sum_ac - 20'(low1 >>> 16);
wire signed [20:0] gap2  = stage - 20'(low2 >>> 16);
wire signed [23:0] tone  = 24'(20'(low2 >>> 16)) + (24'(gap2) >>> 4) + (24'(gap2) >>> 5);      // 2K of 22K
wire signed [23:0] loud  = dark ? tone >>> 1 : tone <<< 1;
always @(posedge aud_clk) begin
	dac_v <= $signed(lp[23:8]) * $signed({1'b0, vol});
	if (ce) begin
		dc1 <= dc1 + (ac1 <<< 2);                             // 3.6 Hz
		dc2 <= dc2 + (ac2 <<< 2);
		dc3 <= dc3 + (ac3 <<< 6);                             // 58 Hz
		dc4 <= dc4 + (ac4 <<< 2);
		lp  <= lp + (bp >>> 4);
		bp  <= bp + (hp >>> 4);
		case (ay_a[2][1:0])
			2'd0: dull <= {ay3x6, 16'd0};
			2'd1: dull <= dull + (dif3 <<< 4);
			2'd2: dull <= dull + (dif3 <<< 3);
			2'd3: dull <= dull + (dif3 <<< 2) + (dif3 <<< 0);
		endcase
		s1  <= clip(ac1);
		s2  <= clip(ac2);
		s3f <= clip(ay3f);
		s3  <= clip((s3f <<< 3) + (s3f >>> 2));
		s4  <= clip(ac4);
		case (trim)
			2'd0: eng_t <= (eng <<< 1) + (eng >>> 1);
			2'd1: eng_t <= eng + (eng >>> 2);
			2'd2: eng_t <= (eng >>> 1) + (eng >>> 3);
			2'd3: eng_t <= (eng <<< 2) + eng;
		endcase
		sum   <= s1 + s2 + s3 + s4 + eng_t;
		low0  <= low0 + 36'(gap0 * 18'sd22);                  // 20 Hz
		low1  <= low1 + 36'(gap1 * 18'sd17);                  // 1M, 0.01 uF: 16 Hz
		low2  <= low2 + 36'(gap2 * 18'sd79);                  // 22K, 0.1 uF: 72 Hz
		audio <= (!run || !port_e) ? 16'sd0 : (loud > 24'sd32767) ? 16'sh7FFF : (loud < -24'sd32768) ? 16'sh8000 : loud[15:0];
	end
	if (!run) audio <= 0;
end

endmodule
