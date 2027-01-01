//============================================================================
//  3-D Bowling (Meadows Games, 1978)
//
//  Written from drawing 025-0068 of Meadows Games ("Game Board", in the manual
//  of Gypsy Juggler). The places of the ROMs on that board are those of the
//  ROMs of 3-D Bowling: A5, A13, E15, H8 to H12.
//
//    Crystal 5 MHz = one dot. 320 dots a line = 15.625 kHz, 262 lines = 59.637 Hz.
//    Processor 2650 at 625 kHz, a cycle is three clocks, 40 clocks a line.
//
//      0000-0BFF, 1000-17FF  program
//      0C00 R  player 1    0C01 R  player 2    0C02 R  dot counter    0C03 R  switches
//      0C00 W  8 bits for the sound board      0C03 W  forget the coin
//      0D00, 0D01 W  bowler and ball across the lines    0D04, 0D05 W  down the picture
//      0D08, 0D09 W  bits 0-3 which figure, bit 4 lines, bit 5 dots in the other order
//      0E00-0EFF  memory
//      1C00-1FFF  picture memory, 32 x 32 cells, 28 rows are visible
//    A coin gives the interrupt. SENSE is high for six lines, once a picture.
//
//  h is the board's own dot counter: 2 x (C to J) + B. The picture is 8 dots
//  late, the dots 8 to 263 are visible. The line counter goes on at dot 304.
//
//  Not built: the two small dots of 0D02, 0D03, 0D06 and 0D07. The game never
//  brings them into the picture.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// SENSE rises once in every picture, from the board's drawing 025-0068 in the manual; this
// differs from MAME, where it rises in every second one and the game runs at half speed.
//
// The processor waits for the picture memory, from the same drawing in the manual; MAME does
// not model this.
module bowl3d_board
#(
	parameter DOT = 8                // clocks for a dot, 8 = 40 MHz. The simulation takes 3
)
(
	input             clk,
	input             reset,
	input             pause,

	input             rom_wr,        // 0000 program (five times 0400), 1400 characters, 1800 A5, 1C00 A13
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,           // as the program reads them
	input       [7:0] in1,
	input       [7:0] dsw,
	input             coin,          // 1 = the switch is closed

	input             flip,
	input             cocktail,      // picture of player 2 upside down, as FLAG does on the older board 025-0060
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	input             as_mame,       // simulation: every instruction in one moment, as in MAME
	input             x_on,          // simulation: SENSE, coin and dot counter as MAME 0.276 has them
	input             x_sense,
	input       [7:0] x_dots,

	output            ce_pix,
	output reg  [1:0] level,         // how many of characters, bowler and ball are lit here
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output reg  [7:0] sound,
	output            flag,
	output            frozen
);

////////////////////   BEAM   ////////////////////

reg [3:0] sub = 0;
reg [8:0] h = 0, v = 0;
wire      ce_dot = (sub == DOT - 1);
assign    ce_pix = ce_dot;
always @(posedge clk) begin
	sub <= ce_dot ? 4'd0 : sub + 1'd1;
	if (ce_dot) begin
		h <= (h == 9'd319) ? 9'd0 : h + 1'd1;
		if (h == 9'd303) v <= (v == 9'd261) ? 9'd0 : v + 1'd1;
	end
end
wire vb = (v >= 9'd240) || (v < 9'd16);

// Flip-flop A8: line 257 to 261 and 0. The counters of bowler and ball stand still
reg  sense_ff = 0;
always @(posedge clk) if (ce_dot && h == 9'd303) sense_ff <= v[8];
wire sense = x_on ? x_sense : sense_ff;

// Pause begins and ends at one place of the picture
reg stop = 0;
always @(posedge clk) begin
	if (ce_dot && h == 9'd0 && v == 9'd100) stop <= pause;
	if (reset) stop <= 0;
end
assign frozen = stop;

////////////////////   PROCESSOR   ////////////////////

wire [14:0] ca;
wire  [7:0] cdo;
reg   [7:0] cdi;
wire        rd, wr, io, io_ext, intack, first, ret_taken;
reg         ce_cpu = 0;
reg         irq = 0;

s2650 cpu
(
	.clk(clk), .ce(ce_cpu), .reset(reset),
	.addr(ca), .dout(cdo), .din(cdi), .rd(rd), .wr(wr), .io(io), .io_ext(io_ext), .intack(intack),
	.irq(irq), .halt_n(1'b1), .sense(sense), .flag(flag), .first(first), .ret_taken(ret_taken)
);

wire mem    = (rd | wr) && !io && !intack;
wire cs_vid = mem && ca[12:10] == 3'd7;
wire cs_rom = mem && ca[11:10] != 2'd3;
wire cs_io  = mem && ca[12:8] == 5'h0C;
wire cs_obj = mem && ca[12:8] == 5'h0D;
wire cs_ram = mem && ca[12:8] == 5'h0E;

// The picture memory answers only when the beam does not need it: after dot 288 of
// every line and in the vertical blanking also after dots 32 and 160 (A9, A14, A15).
// Until then the processor stays in the last clock of its cycle.
reg [1:0] t = 0;
reg       ack = 0, seen = 0;
wire      rise = ce_dot && h[2:0] == 3'd3;
wire      fall = ce_dot && h[2:0] == 3'd7;
wire      open = (h == 9'd287) || (vb && (h == 9'd31 || h == 9'd159));
wire      done = rise && t == 2'd2 && (!cs_vid || seen);
reg [7:0] dots;                                   // the dot counter, when the 2650 takes the data
function [7:0] turn(input [7:0] x); turn = {x[0], x[1], x[2], x[3], x[4], x[5], x[6], x[7]}; endfunction

`ifdef VERILATOR
// Simulation: MAME does an instruction at once and then lets its time pass. The time of
// the wait counts from the end of the instruction, as in sim/mame_board.patch
localparam signed [15:0] CYCLE = 24 * DOT;
localparam LAG = 0;
reg signed [15:0] owe = 0;
reg   [1:0] step = 0;
reg         ret_old = 0;
wire signed [15:0] owe_n = owe + CYCLE - 16'sd1;
// place of the beam at the end of the instruction
function [31:0] at(input [8:0] vv, input [8:0] hh, input [3:0] ss, input signed [15:0] oo);
	at = (((32'(vv) + 262) * 320 + 32'(hh) - ((hh >= 304) ? 320 : 0)) * DOT + 32'(ss) + 32'(signed'(oo)) + 32'(CYCLE)) / DOT;
endfunction
function [15:0] wait_n(input [31:0] now);         // clocks of the 2650
	integer from, e;
	begin
		from = now - 12; e = from + 1;             // 16 dots back, and MAME's clock is 4 dots late
		while (!(e % 320 == 288 || ((e % 320 == 32 || e % 320 == 160) && ((e / 320) % 262 >= 240 || (e / 320) % 262 < 16)))) e = e + 1;
		wait_n = (e - from < 4) ? 16'd0 : 16'((e - from - 4) / 8);
	end
endfunction
`endif

always @(posedge clk) begin
	ce_cpu <= 0;
	if (fall) dots <= turn(h[7:0]);
`ifdef VERILATOR
	if (as_mame) begin
		step <= step + 1'd1;
		owe  <= owe - 16'sd1;
		if (ret_taken && !ret_old) begin owe <= owe + 2 * CYCLE - 16'sd1; ret_old <= 1; end
		else if (ce_cpu) begin owe <= owe_n + ((cs_vid && !x_on) ? 16'(wait_n(at(v, h, sub, owe)) * 8 * DOT) : 16'sd0); ret_old <= 0; end
		else if (first && owe > 0) step <= 0;
		else if (step == 2 && cs_io) dots <= x_on ? x_dots : turn(8'(at(v, h, sub, owe) % 320));
		else if (step == 3) ce_cpu <= 1;
		if (reset) owe <= 0;
	end
	else
`endif
	if (!stop) begin
		if (fall) seen <= ack;
		if (ce_dot && open && cs_vid && t != 0) ack <= 1;
		if (rise && t != 2'd2) t <= t + 1'd1;
		if (done) begin ce_cpu <= 1; t <= 0; ack <= 0; seen <= 0; end
	end
	if (reset) begin t <= 0; ack <= 0; seen <= 0; ce_cpu <= 0; end
end

////////////////////   INPUTS AND OUTPUTS   ////////////////////

wire we = ce_cpu && wr;

// A closing coin switch sets the interrupt, however long it stays closed (H1)
reg coin_old = 1;
always @(posedge clk) begin
	if (!stop) coin_old <= coin;
	if (x_on) irq <= coin;
	else if (!stop) begin
		if (coin & ~coin_old) irq <= 1;
		if (we && cs_io && ca[1:0] == 2'd3) irq <= 0;
	end
	if (we && cs_io && ca[1:0] == 2'd0) sound <= cdo;
	if (reset) begin irq <= 0; coin_old <= 1; sound <= 0; end
end

// The board loads counters which run with the beam. They stand still while SENSE is high,
// a write at another time gives another place.
reg  [7:0] ox[2], oy[2];
reg  [5:0] of[2];
wire [7:0] nx = (sense_ff || h[8] || as_mame) ? 8'd0 : h[7:0];
wire [7:0] ny = (sense_ff || as_mame) ? 8'd0 : v[7:0] - ((h >= 9'd272 && h < 9'd304) ? 8'd0 : 8'd1);
always @(posedge clk) begin
	if (we && cs_obj && !ca[1]) case (ca[3:2])
		2'd0: ox[ca[0]] <= cdo + nx;
		2'd1: oy[ca[0]] <= cdo + ny;
		2'd2: of[ca[0]] <= cdo[5:0];
		default: ;
	endcase
	if (reset) begin ox[0] <= 0; ox[1] <= 0; oy[0] <= 0; oy[1] <= 0; of[0] <= 0; of[1] <= 0; end
end

////////////////////   MEMORY   ////////////////////

wire [7:0] rom_q, ram_q, vid_q, cell_q, char_q;
wire [7:0] obj_q[2];
wire [7:0] fx, fy;

// Program: 0000, 0400, 0800, 1000, 1400 of the processor, without the gap
wire [12:0] ra = rom_wr ? rom_addr : {ca[12] ? {2'b00, ca[10]} + 3'd3 : {1'b0, ca[11:10]}, ca[9:0]};
dpram #(13, 8) rom (.clk(clk), .a_addr(ra), .a_din(rom_data), .a_we(rom_wr), .a_dout(rom_q), .b_addr(13'd0), .b_dout());
dpram #(8, 8)  ram (.clk(clk), .a_addr(ca[7:0]), .a_din(cdo), .a_we(we && cs_ram), .a_dout(ram_q), .b_addr(8'd0), .b_dout());
dpram #(10, 8) vid (.clk(clk), .a_addr(ca[9:0]), .a_din(cdo), .a_we(we && cs_vid), .a_dout(vid_q), .b_addr({fy[7:3], fx[7:3]}), .b_dout(cell_q));

always @(*) begin
	cdi = 8'h00;
	if      (intack) cdi = 8'h82;
	else if (cs_vid) cdi = vid_q;
	else if (cs_rom) cdi = (ca[12:11] == 2'b11) ? 8'h00 : rom_q;
	else if (cs_ram) cdi = ram_q;
	else if (cs_io)  case (ca[1:0])
		2'd0: cdi = in0;
		2'd1: cdi = in1;
		2'd2: cdi = dots;
		2'd3: cdi = dsw;
	endcase
end

////////////////////   PICTURE   ////////////////////

wire turned = flip ^ (cocktail & flag);
wire [7:0] px = h[7:0] - 8'd8;
assign fx = turned ? ~px : px;
assign fy = turned ? ~v[7:0] : v[7:0];

dpram #(10, 8) chars (.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[12:10] == 3'd5), .a_dout(), .b_addr({cell_q[6:0], fy[2:0]}), .b_dout(char_q));

// Bowler (A5) and ball (A13), 16 x 16 dots
wire [1:0] lit;
genvar k;
generate for (k = 0; k < 2; k = k + 1) begin : object
	wire [8:0] dx  = {1'b0, fx} - {1'b0, ox[k]} + 9'd18;
	wire [8:0] dy  = {1'b0, fy} - {1'b0, oy[k]} + 9'd14;
	wire       hit = (dx[7:4] == 0) && (dy[7:4] == 0) && !(as_mame && (dx[8] | dy[8]));
	wire [3:0] col = dx[3:0] ^ {4{of[k][5]}};
	wire [3:0] row = dy[3:0] ^ {4{~(of[k][4] | x_on)}};
	dpram #(9, 8) pat (.clk(clk), .a_addr(rom_addr[8:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[12:9] == {3'd6 + k[0], 1'b0}), .a_dout(), .b_addr({of[k][3:0], row, col[3]}), .b_dout(obj_q[k]));
	assign lit[k] = hit && obj_q[k][~col[2:0]];
end endgenerate

wire       dot  = char_q[~fx[2:0]];
wire       show = (h >= 9'd8) && (h < 9'd264);
// A new position is taken over in the middle of the picture, far from both pulses, so that none is cut or doubled
reg  [3:0] h_use = 0, v_use = 0;
always @(posedge clk) if (ce_dot && h == 9'd100 && v == 9'd120) begin h_use <= h_adj; v_use <= v_adj; end
wire [8:0] hs_at  = 9'd272 + {5'd0, h_use} - ((h_use > 4'd9)  ? 9'd16 : 9'd0);   // 0 to 9 and -6 to -1
wire [8:0] vs_at  = 9'd243 + {5'd0, v_use} - ((v_use > 4'd12) ? 9'd16 : 9'd0);   // 0 to 12 and -3 to -1

always @(posedge clk) if (ce_dot) begin
	level  <= {1'b0, dot} + {1'b0, lit[0]} + {1'b0, lit[1]};
	hblank <= !show;
	if (!show) vblank <= vb;
	hsync  <= (h >= hs_at) && (h < hs_at + 9'd32);
	if (h == hs_at) vsync <= (v >= vs_at) && (v < vs_at + 9'd4);
end

endmodule
