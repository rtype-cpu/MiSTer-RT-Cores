//============================================================================
//  El Fin Del Tiempo: sound half of the board
//
//  6802 with a 14.318 MHz crystal (cycle 894.9 kHz), two AY-3-8910 at 1.79 MHz.
//  The main program puts a command on an 8255 and sets a flip-flop; a second
//  one is set 437 times a second. Either of them interrupts the 6802, which
//  reads them at port B of the second AY and clears them with port B of the
//  first one: bit 2 the command, bit 3 the timer.
//
//  6000 and 7000 choose capacitors at the six outputs, two bits each.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,
	input             ce_ay,          // 1.79 MHz
	input             ce_cpu,         // 895 kHz, together with ce_ay
	input             reset,
	input             as_mame,        // interrupt and flags as in MAME

	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] command,        // 8255 port A
	input             strobe,         // 8255 port B bit 3

	output reg signed [15:0] audio
);

wire [15:0] a;
wire  [7:0] dout;
wire        we;
reg   [7:0] din;
reg         timer_f = 0, cmd_f = 0, hold = 0;

cpu6802 cpu
(
	.clk(clk), .cen(ce_cpu), .rst(reset), .irq(as_mame ? hold : (timer_f | cmd_f)), .nmi(1'b0),
	.din(din), .addr(a), .dout(dout), .we(we), .sync(), .pc_o()
);

wire w = ce_cpu & we;
wire sel_iram = a[15:7] == 0;
wire sel_ram  = a[15:10] == 6'b1000_00;
wire sel_ay1  = a[15:9] == 7'b1001_000;
wire sel_ay1a = a[15:9] == 7'b1001_001;
wire sel_ay2  = a[15:9] == 7'b1001_010;
wire sel_ay2a = a[15:9] == 7'b1001_011;

wire [7:0] iram_q, ram_q, rom_q, ay1_q, ay2_q;
always @(posedge clk) din <= &a[15:13] ? rom_q : sel_iram ? iram_q : sel_ram ? ram_q : sel_ay1 ? ay1_q : sel_ay2 ? ay2_q : 8'h00;

reg [9:0] clr = 0;
always @(posedge clk) clr <= reset ? clr + 1'd1 : 10'd0;

dpram #(13) rom (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(), .b_addr(a[12:0]), .b_dout(rom_q));
dpram #(7)  iram(.clk(clk), .a_addr(reset ? clr[6:0] : a[6:0]), .a_din(reset ? 8'h00 : dout), .a_we(reset | (w & sel_iram)), .a_dout(iram_q), .b_addr(7'd0), .b_dout());
dpram #(10) ram (.clk(clk), .a_addr(reset ? clr : a[9:0]), .a_din(reset ? 8'h00 : dout), .a_we(reset | (w & sel_ram)), .a_dout(ram_q), .b_addr(10'd0), .b_dout());

// ---------------------------------------------------------------- the two flags

reg [10:0] div = 0;
reg        strobe_old = 0;
wire [7:0] ay1_b;                      // port B of the first chip, an output
reg  [7:0] ay1_b_old = 0;
wire       tick = ce_cpu && (&div);

always @(posedge clk) begin
	strobe_old <= strobe;
	ay1_b_old  <= ay1_b;
	if (ce_cpu) div <= div + 1'd1;

	if (tick) begin timer_f <= 1; hold <= 1; end
	else if (ay1_b[3] & ~ay1_b_old[3]) timer_f <= 0;
	if (ce_cpu && a == 16'hFFF8) hold <= 0;

	if (strobe & ~strobe_old) cmd_f <= 1;
	else if (as_mame ? (w & sel_ay1 & portb_sel & dout[2]) : (ay1_b[2] & ~ay1_b_old[2])) cmd_f <= 0;

	if (reset) begin div <= 0; timer_f <= 0; hold <= 0; cmd_f <= as_mame; end
end

reg portb_sel = 0;                     // register 15 of the first chip is chosen
always @(posedge clk) if (w & sel_ay1a) portb_sel <= dout == 8'h0F;

wire [7:0] flags = {6'h3F, cmd_f, as_mame | timer_f};

// ---------------------------------------------------------------- sound chips

wire [3:0] lev[0:5];
ay8910 ay1
(
	.clk(clk), .ce(ce_ay), .reset(reset), .wr_addr(w & sel_ay1a), .wr_data(w & sel_ay1), .din(dout), .dout(ay1_q),
	.port_a(command), .port_b(as_mame ? flags : 8'hFF), .port_b_o(ay1_b), .lev_a(lev[0]), .lev_b(lev[1]), .lev_c(lev[2])
);
ay8910 ay2
(
	.clk(clk), .ce(ce_ay), .reset(reset), .wr_addr(w & sel_ay2a), .wr_data(w & sel_ay2), .din(dout), .dout(ay2_q),
	.port_a(8'hFF), .port_b(flags), .port_b_o(), .lev_a(lev[3]), .lev_b(lev[4]), .lev_c(lev[5])
);

// measured levels of an AY-3-8910 output with 1 kOhm, 8191 is the loudest
function [12:0] volt(input [3:0] l);
	case (l)
		 0: volt = 13'd0;    1: volt = 13'd111;  2: volt = 13'd145;  3: volt = 13'd189;
		 4: volt = 13'd257;  5: volt = 13'd357;  6: volt = 13'd479;  7: volt = 13'd780;
		 8: volt = 13'd962;  9: volt = 13'd1576; 10: volt = 13'd2181; 11: volt = 13'd2897;
		12: volt = 13'd3871; 13: volt = 13'd4904; 14: volt = 13'd6491; 15: volt = 13'd8191;
	endcase
endfunction

// ---------------------------------------------------------------- capacitors

reg [11:0] filt = 0;
always @(posedge clk) begin
	if (w && a[15:12] == 4'h6) filt[5:0]  <= dout[5:0];
	if (w && a[15:12] == 4'h7) filt[11:6] <= dout[5:0];
	if (reset) filt <= 0;
end

// One after the other with ce_cpu: y += (x - y) * k / 65536
// for 706 ohm and 47 nF, 220 nF or both, the values Konami used the same way
reg  [3:0] st = 0;
reg  [2:0] ch = 0;
reg [22:0] y[0:5];                     // 13.10
reg signed [23:0] diff;
reg [16:0] k;
reg signed [41:0] prod;
reg [15:0] sum = 0;
wire [22:0] y_new = y[ch] + prod[38:16];
wire [1:0] fs = filt[ch*2 +: 2];

always @(posedge clk) begin
	case (st)
		0: if (ce_cpu) begin st <= 1; ch <= 0; sum <= 0; end
		1: begin
			diff <= $signed({1'b0, volt(lev[ch]), 10'd0}) - $signed({1'b0, y[ch]});
			k    <= fs == 0 ? 17'd65536 : fs == 1 ? 17'd2170 : fs == 2 ? 17'd470 : 17'd387;
			st   <= 2;
		end
		2: begin prod <= diff * $signed({1'b0, k}); st <= 3; end
		3: begin
			y[ch] <= y_new;
			sum   <= sum + y_new[22:10];
			ch    <= ch + 1'd1;
			st    <= ch == 5 ? 4'd4 : 4'd1;
		end
		default: begin audio <= sum[15] ? 16'sh7FFF : sum; st <= 0; end
	endcase
	if (reset) begin y[0] <= 0; y[1] <= 0; y[2] <= 0; y[3] <= 0; y[4] <= 0; y[5] <= 0; end
end

endmodule
