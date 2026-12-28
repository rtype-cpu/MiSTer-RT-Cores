//============================================================================
//  Memories: one port that writes and reads, one that reads
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dpram #(parameter AW = 10, DW = 8, INIT = 0)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,
	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_dout
);

// Both ports can meet at one word in one clock. Port b then gets the old word, and
// must: without no_rw_check Quartus sets the memory block to do the same.
reg [DW-1:0] mem[2**AW];
integer i;
initial for (i = 0; i < 2**AW; i = i + 1) mem[i] = INIT ? {DW{1'b1}} : {DW{1'b0}};

always @(posedge clk) begin
	if (a_we) begin
		mem[a_addr] <= a_din;
		a_dout      <= a_din;                   // the memory blocks can't give the old word here
	end
	else a_dout <= mem[a_addr];
end
always @(posedge clk) b_dout <= mem[b_addr];

endmodule

// one port
module spram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] addr,
	input      [DW-1:0] din,
	input               we,
	output reg [DW-1:0] dout
);
(* ramstyle = "M10K, no_rw_check" *) reg [DW-1:0] mem[2**AW];
always @(posedge clk) begin
	if (we) mem[addr] <= din;
	dout <= mem[addr];
end
endmodule

// 38400 words for one bank of the picture: writes and reads at different addresses.
// Made of pieces of 2048 words, because they fill the memory blocks to the last bit
module pictram
(
	input             clk,
	input      [15:0] waddr,
	input       [9:0] din,
	input             we,
	input      [15:0] raddr,
	output reg  [9:0] dout
);

wire [9:0] q[32];
reg  [4:0] sel;
always @(posedge clk) begin
	sel  <= raddr[15:11];
	dout <= q[sel];
end

genvar i;
generate for (i = 0; i < 32; i = i + 1) begin : piece
	if (i < 19) pictpart part(.clk(clk), .waddr(waddr[10:0]), .din(din), .we(we && waddr[15:11] == i), .raddr(raddr[10:0]), .dout(q[i]));
	else assign q[i] = 10'd0;
end endgenerate

endmodule

module pictpart
(
	input             clk,
	input      [10:0] waddr,
	input       [9:0] din,
	input             we,
	input      [10:0] raddr,
	output reg  [9:0] dout
);
(* ramstyle = "M10K, no_rw_check" *) reg [9:0] mem[2048];  // starts with zeros
always @(posedge clk) begin
	if (we) mem[waddr] <= din;
	dout <= mem[raddr];
end
endmodule
