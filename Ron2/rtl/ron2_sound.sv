//============================================================================
//  Futari Mahjong Ron II: 8035, AY-3-8910 and the four spoken words
//
//  The 8035 has its own crystal of 3.579545 MHz, and its T0 pin clocks the
//  AY-3-8910 with a third of that. The two 8-bit ports of the AY-3-8910 start
//  the words: port B is a start or end page, port A bit 7 stores it (bit 6
//  high: start, low: end and go), bit 5 stops. ROM 4C then goes out bit by bit
//  (74LS151 and 74LS74 next to it), as a delta modulated voice.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ron2_sound
#(parameter MUL = 2)                  // clocks for each clock of the 15.46848 MHz crystal
(
	input             clk,
`ifdef VERILATOR
	input             snd_clk,         // has an edge only where the 8035 or the AY-3-8910 does something
	output            snd_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,         // simulation: MAME's reading of port 2, no voice
	input       [1:0] pitch,           // voice clock, the trimmer VR1

	input       [7:0] cmd,             // port 7 of the Z80: 7 run, 6 go, 3-0 sound

	input             rom_wr,          // 0000 program (4A), 0800 voice (4C)
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

// 3.579545 MHz out of the main clock
localparam [27:0] STEP = 28'd3579545, FULL = 28'd15468480 * MUL;
reg  [27:0] acc = 0;
wire [27:0] nxt = acc + STEP;
reg         tick = 0;
always @(posedge clk) begin
	tick <= 0;
	if (!pause) begin
		if (nxt >= FULL) begin acc <= nxt - FULL; tick <= 1; end
		else acc <= nxt;
	end
end
reg [1:0] d3 = 0;
reg [3:0] d15 = 0;
always @(posedge clk) if (tick) begin
	d3  <= (d3 == 2) ? 2'd0 : d3 + 1'd1;
	d15 <= (d15 == 14) ? 4'd0 : d15 + 1'd1;
end
wire cen_ay  = tick && d3 == 0;
wire cen_mcu = tick && d15 == 0;

`ifndef VERILATOR
wire        snd_clk = clk;
`endif
wire        mcu_rst = reset | ~cmd[7];
wire [11:0] pa;
wire  [7:0] pd, p1, p2;
dpram #(11) prog
(
	.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[12:11] == 0), .a_dout(),
	.b_addr(pa[10:0]), .b_dout(pd)
);

// The number of the sound is on P2 3 to 6. P2 6 is also an output, low most of the time; the program needs the bit all the same
i8035 mcu
(
	.clk(snd_clk), .cen(cen_mcu), .rst(mcu_rst), .rom_a(pa), .rom_d(pd),
	.p1_i(8'hFF), .p2_i({cmd[4:0], 3'b000}), .p2_f(as_mame ? 8'h00 : 8'h78), .p1_o(p1), .p2_o(p2),
	.t0(1'b1), .t1(~cmd[6]), .int_n(1'b1), .io_a(), .io_do(), .io_di(8'hFF), .io_rd(), .io_wr(), .pc_o()
);

// P2 7 is BC1 and P2 6 BDIR. MAME takes 5F for "the next value is a register" and FF for "the next value is data"
reg  bdir, bc1;
`ifdef VERILATOR
reg        reg_next = 0;
reg  [7:0] m_reg = 0, p1_old = 8'hFF, p2_old = 8'hFF;
reg        outl_old = 0, m_bdir = 0, m_bc1 = 0;
assign     snd_step = tick | m_bdir | reset;
wire       outl_p1 = mcu.st == 6 && (mcu.op == 8'h39);
assign     snd_step = tick | m_bdir | reset;
always @(posedge clk) begin
	outl_old <= outl_p1;
	p2_old <= p2;
	if (p2 != p2_old) begin if (p2 == 8'hFF) reg_next <= 0; if (p2 == 8'h5F) reg_next <= 1; end
	m_bdir <= 0; m_bc1 <= 0;
	if (outl_old & ~outl_p1) begin m_bdir <= 1; m_bc1 <= reg_next; end
	if (reset) reg_next <= 0;
end
always @* begin bdir = as_mame ? m_bdir : p2[6]; bc1 = as_mame ? m_bc1 : p2[7]; end
`else
always @* begin bdir = p2[6]; bc1 = p2[7]; end
`endif

wire [7:0] a, b, c, ioa, iob;
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay
(
	.rst_n(~(as_mame ? reset : mcu_rst)), .clk(snd_clk), .clk_en(cen_ay), .bdir(bdir), .bc1(bc1), .din(p1), .sel(1'b1), .dout(),
	.sound(), .A(a), .B(b), .C(c), .sample(),
	.IOA_in(8'hFF), .IOA_out(ioa), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(iob), .IOB_oe()
);

// ---------------------------------------------------------------- the words

reg  [11:0] vdiv = 0;
reg  [11:0] vtop;
always @(posedge clk) case (pitch)              // 16, 14, 18, 20 kHz
	0: vtop <= 967 * MUL - 1;
	1: vtop <= 1105 * MUL - 1;
	2: vtop <= 859 * MUL - 1;
	3: vtop <= 773 * MUL - 1;
endcase

reg   [7:0] first = 0, last = 0;
reg  [14:0] pos = 0;                             // bit of the ROM
reg         talk = 0, dbit = 0, store = 0;
wire  [7:0] vq;
dpram #(12) words
(
	.clk(clk), .a_addr({~rom_addr[11], rom_addr[10:0]}), .a_din(rom_data), .a_we(rom_wr && rom_addr[12:11] != 0 && rom_addr[12:11] != 3), .a_dout(),
	.b_addr(pos[14:3]), .b_dout(vq)
);
wire [14:0] pos_next = pos + 1'd1;
always @(posedge clk) begin
	store <= ioa[7];
	if (!pause) begin
		vdiv <= (vdiv >= vtop) ? 12'd0 : vdiv + 1'd1;
		if (vdiv == 0 && talk) begin
			dbit <= vq[~pos[2:0]];
			pos  <= pos_next;
			if (pos_next[6:0] == 0 && pos_next[14:7] == last) talk <= 0;
		end
	end
	if (ioa[7] & ~store) begin
		if (ioa[6]) first <= iob;
		else begin last <= iob; pos <= {first, 7'd0}; talk <= 1; end
	end
	if (ioa[5] | mcu_rst | as_mame) talk <= 0;
end

// One resistor and capacitor of about 1 ms turn the bits into the voice, a second of 0.07 ms takes the clock out
localparam integer FS = 128 * MUL;               // 120.8 kHz
reg  [8:0] fdiv = 0;
reg signed [23:0] v1 = 0, v2 = 0;
wire signed [23:0] vin = !talk ? 24'sd0 : dbit ? 24'sd4000000 : -24'sd4000000;
wire signed [23:0] e1 = (vin - v1) >>> 7;
wire signed [23:0] e2 = (v1 - v2) >>> 3;
always @(posedge clk) begin
	if (!pause) begin
		fdiv <= (fdiv == FS - 1) ? 9'd0 : fdiv + 1'd1;
		if (fdiv == 0) begin v1 <= v1 + e1; v2 <= v2 + e2; end
	end
	if (reset) begin v1 <= 0; v2 <= 0; end
end

// ---------------------------------------------------------------- together

wire  [9:0] three = {2'd0, a} + {2'd0, b} + {2'd0, c};
wire signed [19:0] sum = $signed({5'd0, three, 5'd0}) + $signed(v2[23:9]);
always @(posedge clk) audio <= sum > 20'sd32767 ? 16'sd32767 : sum < -20'sd32768 ? 16'sh8000 : sum[15:0];

endmodule
