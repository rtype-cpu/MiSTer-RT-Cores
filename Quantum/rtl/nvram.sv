//============================================================================
//  X2212: 256 x 4 RAM with a second memory that keeps its contents
//
//  Recall only marks the RAM as old; words read as saved until they are
//  written again. Store copies the whole RAM in 256 clocks.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module nvram
(
	input            clk,
	input      [7:0] addr,
	input      [3:0] din,
	input            we,
	output     [3:0] dout,
	input            store, recall,

	input            hps_hold,      // the SD card side is at work: a store waits, or starts again later
	input            hps_wr,        // the saved contents, from and to the SD card
	input      [7:0] hps_addr,
	input      [7:0] hps_din,
	output     [7:0] hps_dout,
	output reg       change         // one clock: something new is stored completely
);

reg [255:0] fresh = 0;
reg   [8:0] cp = 9'h100;            // copy counter, bit 8: idle
reg   [8:0] cpd = 9'h100;
reg         store_old = 0, recall_old = 0, recall_wait = 0, store_wait = 0, new_data = 0;
wire        copy = ~cpd[8] & ~hps_hold;
wire        busy = ~cp[8] | ~cpd[8] | store_wait;

wire [3:0] ram_a, ram_b, sav_a, sav_b;
dpram #(8, 4, 1) ram(.clk(clk), .a_addr(addr), .a_din(din), .a_we(we), .a_dout(ram_a), .b_addr(cp[7:0]), .b_dout(ram_b));

wire       cw = copy & fresh[cpd[7:0]] & ~hps_wr;
wire [7:0] sa = hps_wr ? hps_addr : copy ? cpd[7:0] : hps_addr;
dpram #(8, 4, 1) sav(.clk(clk), .a_addr(sa), .a_din(hps_wr ? hps_din[3:0] : ram_b), .a_we(hps_wr | cw), .a_dout(sav_a),
	.b_addr(addr), .b_dout(sav_b));

assign dout     = fresh[addr] ? ram_a : sav_b;
assign hps_dout = {4'hF, sav_a};

always @(posedge clk) begin
	change <= 0;
	store_old <= store; recall_old <= recall;
	cpd <= cp;
	if (hps_hold) begin                     // give way at once, copy everything later
		if (~cp[8] | ~cpd[8]) store_wait <= 1;
		cp <= 9'h100; cpd <= 9'h100;
	end
	else if (~cp[8]) cp <= cp + 1'd1;
	else if (store_wait & cpd[8]) begin cp <= 0; store_wait <= 0; new_data <= 0; end
	if (store & ~store_old) store_wait <= 1;
	if (cw) new_data <= 1;
	if (copy & cp[8]) change <= new_data | cw;  // the last word
	if (recall & ~recall_old) recall_wait <= 1;
	if (recall_wait & ~busy) begin fresh <= 0; recall_wait <= 0; end
	if (we) fresh[addr] <= 1;
end

endmodule

// asks for the file on the SD card to be written: when the menu is open and there is something new
module nvsave
(
	input      clk,
	input      change, menu,
	output reg req = 0
);

reg dirty = 0;
always @(posedge clk) begin
	req <= menu & dirty & ~req;
	if (change) dirty <= 1;
	else if (menu & dirty) dirty <= 0;
end

endmodule
