//============================================================================
//  "Toybox" protection chip (TBSOP01, a microcontroller with an unread program)
//
//  Works like MAME's description of it: the game writes FFFF to four addresses,
//  then the chip obeys the command in the shared memory at 10:
//    02xx  settings memory -> shared memory      03xx  switches -> shared memory
//    42xx  shared memory -> settings memory      04xx  table [14] of its data ROM
//  12 = place in the shared memory. The data ROM is coded with a table of 256
//  numbers. Bit 0 of the status is 1 while a command runs, the game waits for it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module toybox
(
	input             clk,
	input             reset,

	input       [3:0] com_wr,      // one clock
	input      [15:0] com_d,
	input       [1:0] com_be,
	output            busy,

	input       [7:0] dsw,         // 0 = on

	// shared memory
	output reg [14:0] ram_a,
	output reg  [1:0] ram_we,
	output reg [15:0] ram_d,
	input      [15:0] ram_q,

	// data ROM: 8 words at a time from SDRAM
	output reg        rom_req = 0,
	output     [23:0] rom_addr,
	input             rom_ack,
	input             rom_valid,
	input      [15:0] rom_data,

	// settings memory, MiSTer side
	input             nv_wr,
	input       [6:0] nv_addr,
	input       [7:0] nv_d,
	output      [7:0] nv_q,
	output reg        nv_changed   // one clock
);

reg [15:0] com[0:3];
reg        go = 0;
wire [3:0] full = {&com[3], &com[2], &com[1], &com[0]};
always @(posedge clk) begin
	go <= 0;
	for (int i = 0; i < 4; i++) if (com_wr[i]) begin
		if (com_be[0]) com[i][7:0]  <= com_d[7:0];
		if (com_be[1]) com[i][15:8] <= com_d[15:8];
	end
	if (&full) begin go <= 1; for (int i = 0; i < 4; i++) com[i] <= 0; end
	if (reset) for (int i = 0; i < 4; i++) com[i] <= 0;
end

// ---- settings: 64 words, as the 68000 sees them. New ones are full of ones ----
reg  [5:0] ea;
reg        ewe;
wire [7:0] el, eh, ml, mh;
ram8 #(6, 8, 1) nv_l (.clk(clk), .a(ea), .we(ewe), .d(ram_q[7:0]),  .q(el), .b(nv_addr[6:1]), .web(nv_wr & nv_addr[0]),  .db(nv_d), .qb(ml));
ram8 #(6, 8, 1) nv_h (.clk(clk), .a(ea), .we(ewe), .d(ram_q[15:8]), .q(eh), .b(nv_addr[6:1]), .web(nv_wr & ~nv_addr[0]), .db(nv_d), .qb(mh));
reg nv_low; always @(posedge clk) nv_low <= nv_addr[0];
assign nv_q = nv_low ? ml : mh;

// ---- data ROM ----
reg  [7:0] code[0:255];
initial $readmemh("toybox.hex", code);
reg [15:0] buff[0:7];
reg  [2:0] bw;
reg [16:1] ra;                     // word in the ROM
reg        filled;
assign rom_addr = {8'b0000_1000, ra[16:4], 3'd0};
always @(posedge clk) if (rom_valid) buff[bw] <= rom_data;
reg [15:0] raw, key;
wire [15:0] plain = {raw[15:8] + key[15:8], raw[7:0] + key[7:0]};   // first byte in the high half

localparam [3:0] IDLE = 0, GET1 = 1, GET2 = 2, GET3 = 3, GET4 = 4, DO = 5, LOAD = 6, SAVE = 7, FETCH = 8, WORD = 9, KEY = 10, USE = 11, WAIT = 12;
reg  [3:0] st = IDLE;
reg [15:0] cmd, dest, par, count, start;
reg  [6:0] n;
reg  [1:0] head;                   // reading the table: 2 = start, 1 = length
assign busy = (st != IDLE) | go;

always @(posedge clk) begin
	ram_we <= 0; ewe <= 0; nv_changed <= 0;
	if (rom_ack) rom_req <= 0;
	if (rom_valid) begin bw <= bw + 1'd1; if (bw == 7) filled <= 1; end

	case (st)
	IDLE: if (go) begin ram_a <= 15'h08; st <= GET1; end
	GET1: begin ram_a <= 15'h09; st <= GET2; end
	GET2: begin cmd <= ram_q; ram_a <= 15'h0A; st <= GET3; end
	GET3: begin dest <= ram_q; st <= GET4; end
	GET4: begin par <= ram_q; st <= DO; end
	DO: begin
		n <= 0; ram_a <= dest[15:1]; ea <= 0;
		case (cmd[15:8])
			8'h02: st <= LOAD;
			8'h42: st <= SAVE;
			8'h03: begin ram_we <= 2'b11; ram_d <= {dsw, 8'h00}; st <= WAIT; end
			8'h04: begin head <= 2; ra <= {8'h80, par[5:0], 2'd1}; st <= FETCH; end
			default: st <= IDLE;
		endcase
	end
	// 64 words, two clocks each
	LOAD: begin
		n <= n + 1'd1; ea <= n[6:1] + 1'd1;
		if (n[0]) begin
			ram_we <= 2'b11; ram_d <= {eh, el}; ram_a <= dest[15:1] + n[6:1];
			if (n == 7'd127) st <= WAIT;
		end
		else ea <= n[6:1];
	end
	SAVE: begin
		n <= n + 1'd1;
		if (n[0]) ram_a <= dest[15:1] + n[6:1] + 1'd1;
		if (n[0]) begin ewe <= 1; ea <= n[6:1]; end
		if (n == 7'd127) begin nv_changed <= 1; st <= WAIT; end
	end
	WAIT: st <= IDLE;

	FETCH: begin bw <= 0; filled <= 0; rom_req <= 1; st <= WORD; end
	WORD: if (filled) begin raw <= {buff[ra[3:1]][7:0], buff[ra[3:1]][15:8]}; key[15:8] <= code[{ra[7:1], 1'b0}]; st <= KEY; end
	KEY: begin key[7:0] <= code[{ra[7:1], 1'b1}]; st <= USE; end
	USE: begin
		ra <= ra + 1'd1;
		st <= &ra[3:1] ? FETCH : WORD;
		if (head == 2) begin start <= plain; head <= 1; end
		else if (head == 1) begin
			count <= plain; head <= 0;
			ra <= {1'b1, start[15:1]}; ram_a <= dest[15:1] - 1'd1;
			st <= plain == 0 ? IDLE : FETCH;
		end
		else begin
			ram_we <= {1'b1, 1'b1}; ram_d <= plain; ram_a <= ram_a + 1'd1; count <= count - 16'd2;
			// an odd length ends with the second byte of a word (MAME)
			if (count == 1) ram_we <= 2'b01;
			if (count <= 2) st <= WAIT;
		end
	end
	default: st <= IDLE;
	endcase
	if (reset) st <= IDLE;
end

endmodule
