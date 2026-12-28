// 16-bit block RAM with byte enables. Port A reads and writes, port B reads.
// What a block RAM gives for an address that the other port writes in the same clock is not defined, so the new data goes around it.
module ram16 #(parameter int AW = 13) (
	input  logic          clk,
	input  logic [AW-1:0] a_addr,
	input  logic [1:0]    a_we,      // [1] = D15-D8, [0] = D7-D0
	input  logic [15:0]   a_din,
	output logic [15:0]   a_dout,
	input  logic [AW-1:0] b_addr,
	output logic [15:0]   b_dout
);
	(* ramstyle = "M10K, no_rw_check" *) logic [7:0] hi [0:(1<<AW)-1];
	(* ramstyle = "M10K, no_rw_check" *) logic [7:0] lo [0:(1<<AW)-1];
	always_ff @(posedge clk) begin
		if (a_we[1]) hi[a_addr] <= a_din[15:8];
		a_dout[15:8] <= hi[a_addr];
	end
	always_ff @(posedge clk) begin
		if (a_we[0]) lo[a_addr] <= a_din[7:0];
		a_dout[7:0] <= lo[a_addr];
	end
	logic [15:0] b_q, by_d; logic [1:0] by;
	always_ff @(posedge clk) begin
		b_q <= {hi[b_addr], lo[b_addr]};
		by <= (a_addr == b_addr) ? a_we : 2'b00; by_d <= a_din;
	end
	assign b_dout = {by[1] ? by_d[15:8] : b_q[15:8], by[0] ? by_d[7:0] : b_q[7:0]};
endmodule

// 8-bit block RAM, both ports read and write (settings memory: game and HPS).
module ram8_tdp #(parameter int AW = 13) (
	input  logic          clk,
	input  logic [AW-1:0] a_addr, input logic a_we, input logic [7:0] a_din, output logic [7:0] a_dout,
	input  logic [AW-1:0] b_addr, input logic b_we, input logic [7:0] b_din, output logic [7:0] b_dout
);
	(* ramstyle = "M10K, no_rw_check" *) logic [7:0] mem [0:(1<<AW)-1];
	logic [7:0] a_q, b_q, a_byd, b_byd; logic a_by, b_by;
	always_ff @(posedge clk) begin
		if (a_we) begin mem[a_addr] <= a_din; a_q <= a_din; end
		else a_q <= mem[a_addr];
		a_by <= b_we && !a_we && (a_addr == b_addr); a_byd <= b_din;
	end
	always_ff @(posedge clk) begin
		if (b_we) begin mem[b_addr] <= b_din; b_q <= b_din; end
		else b_q <= mem[b_addr];
		b_by <= a_we && !b_we && (a_addr == b_addr); b_byd <= a_din;
	end
	assign a_dout = a_by ? a_byd : a_q;
	assign b_dout = b_by ? b_byd : b_q;
endmodule
