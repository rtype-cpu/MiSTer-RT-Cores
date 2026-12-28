// 8253 timer, square-wave mode only (the program sets all six counters to mode 3).
// Gates are tied high on the board. Counters are write only here.
module pit8253
(
	input            clk,
	input            reset,
	input            ce,       // counter clock
	input            we,       // one clk
	input      [1:0] a,
	input      [7:0] din,
	output     [2:0] out
);

genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : ch
	reg [1:0]  rw;
	reg        hi;        // next byte is the high one
	reg [7:0]  lo;
	reg [15:0] n;         // programmed count
	reg [16:0] cnt;
	reg        o, run, start;

	wire ctl = we && a == 3 && din[7:6] == i && din[5:4] != 0;
	wire dat = we && a == i;
	wire last = (rw == 2'd3) ? hi : 1'b1;

	always @(posedge clk) begin
		if (reset) begin
			o <= 1; run <= 0; start <= 0; hi <= 0; rw <= 3; n <= 0; cnt <= 0; lo <= 0;
		end
		else begin
			if (ce) begin
				if (start) begin
					start <= 0; run <= 1;
					cnt <= full[16:1] + full[0];
				end
				else if (run) begin
					if (cnt <= 1) begin
						o   <= ~o;
						// high half is the longer one for odd counts
						cnt <= o ? {1'b0, full[16:1]} : full[16:1] + full[0];
					end
					else cnt <= cnt - 1'd1;
				end
			end
			if (ctl) begin
				rw <= din[5:4]; hi <= 0; o <= 1; run <= 0; start <= 0;
			end
			if (dat) begin
				case (rw)
					1: n <= {8'd0, din};
					2: n <= {din, 8'd0};
					default: begin
						hi <= ~hi;
						if (!hi) lo <= din;
						else n <= {din, lo};
					end
				endcase
				if (last && !run) start <= 1;
			end
		end
	end
	wire [16:0] full = (n == 0) ? 17'h10000 : {1'b0, n};
	assign out[i] = o;
end endgenerate

endmodule
