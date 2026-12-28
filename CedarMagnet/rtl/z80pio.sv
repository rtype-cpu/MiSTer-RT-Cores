//
// Z80 PIO without its interrupts and handshake, which the board does not use.
// addr: 0 data A, 1 control A, 2 data B, 3 control B.
// Pins that are inputs read as 1 on the output side (the board has pull-ups there).
//
module z80pio
(
	input            clk, reset,
	input            wr,            // one clock
	input      [1:0] addr,
	input      [7:0] din,
	output reg [7:0] dout,
	input      [7:0] pa_i, pb_i,
	output     [7:0] pa_o, pb_o,
	output reg       pa_wr, pb_wr   // one clock, the port has new data
);
reg [7:0] latch [0:1];
reg [7:0] dir   [0:1];              // 1 = input
reg [1:0] mode  [0:1];
reg [1:0] next  [0:1];              // what the next control byte is: 0 any, 1 direction, 2 mask

wire [7:0] ia = mode[0] == 2'd0 ? 8'h00 : mode[0] == 2'd3 ? dir[0] : 8'hFF;
wire [7:0] ib = mode[1] == 2'd0 ? 8'h00 : mode[1] == 2'd3 ? dir[1] : 8'hFF;
assign pa_o = latch[0] | ia;
assign pb_o = latch[1] | ib;

always @* case (addr)
	2'd0: dout = (latch[0] & ~ia) | (pa_i & ia);
	2'd2: dout = (latch[1] & ~ib) | (pb_i & ib);
	default: dout = 8'hFF;
endcase

wire p = addr[1];
always @(posedge clk) begin
	pa_wr <= 0; pb_wr <= 0;
	if (wr) begin
		if (~addr[0]) begin
			latch[p] <= din;
			if (p) pb_wr <= mode[1] != 2'd1; else pa_wr <= mode[0] != 2'd1;
		end
		else case (next[p])
			2'd1: begin dir[p] <= din; next[p] <= 0; end
			2'd2: next[p] <= 0;
			default:
				if (din[3:0] == 4'hF) begin
					mode[p] <= din[7:6];
					if (din[7:6] == 2'd3) next[p] <= 2'd1;
				end
				else if (din[3:0] == 4'h7 && din[4]) next[p] <= 2'd2;
		endcase
	end
	if (reset) begin
		latch[0] <= 0; latch[1] <= 0; dir[0] <= 0; dir[1] <= 0;
		mode[0] <= 2'd1; mode[1] <= 2'd1; next[0] <= 0; next[1] <= 0;
	end
end
endmodule
