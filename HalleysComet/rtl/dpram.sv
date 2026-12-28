// Block RAMs, one clock, registered read.

// One write port, one read port. SLICE is the depth of one memory block: without it
// Quartus takes 8192 x 1, which wastes a fifth of each block. Writes past WORDS are lost.
module sdpram #(parameter AW = 10, DW = 8, WORDS = 1 << AW, SLICE = 0)
(
	input               clk,
	input               we,
	input      [AW-1:0] wa,
	input      [DW-1:0] wd,
	input      [AW-1:0] ra,
	output reg [DW-1:0] rd
);

(* max_depth = SLICE *) reg [DW-1:0] mem[0:WORDS-1];

always @(posedge clk) if (we && wa < WORDS) mem[wa] <= wd;
always @(posedge clk) rd <= mem[ra];

endmodule

// Two ports that both read and write.
module tdpram #(parameter AW = 10, DW = 8)
(
	input               clk,

	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,

	input      [AW-1:0] b_addr,
	input      [DW-1:0] b_din,
	input               b_we,
	output reg [DW-1:0] b_dout
);

reg [DW-1:0] mem[0:(1<<AW)-1];

always @(posedge clk) begin
	if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end
	else a_dout <= mem[a_addr];
end

always @(posedge clk) begin
	if (b_we) begin mem[b_addr] <= b_din; b_dout <= b_din; end
	else b_dout <= mem[b_addr];
end

endmodule
