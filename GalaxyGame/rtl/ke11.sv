//============================================================================
//  KE11-A Extended Arithmetic Element at 177300: AC and MQ, multiply, divide,
//  normalize and shifts. Written from the KE11-A chapter of the PDP-11/20
//  Processor Handbook, 1972.
//
//  The answer is there at once, the time an operation takes on the real unit
//  is given to the processor as a wait on the next access.
//============================================================================
module ke11
(
	input             clk,
	input             reset,
	input             tick,       // 10 MHz enable
	input             sel,
	input             we, rd,
	input       [2:0] a,          // word address
	input      [15:0] d,
	output reg [15:0] q,
	output      [5:0] stall,
	output            work
);

reg [15:0] ac, mq;
reg  [5:0] sc;
reg        sr0, sr6, sr7;
reg  [5:0] busy;

// The processor needs about 2.2 us to come back with an access
assign stall = (sel && busy > 22) ? busy - 6'd22 : 6'd0;

wire [15:0] sr = {8'd0, sr7, sr6, &ac, ac == 0, mq == 0, {ac, mq} == 0, ac == {16{mq[15]}}, sr0};

always @(posedge clk) case (a)
	1: q <= ac;
	2: q <= mq;
	4: q <= {sr[7:0], 2'b00, sc};
	5: q <= {10'd0, sc};
	default: q <= 0;
endcase

// ---- shifts: one place per clock ----
wire signed [31:0] acmq = {ac, mq};
reg   [5:0] cnt;
reg         left, arith, norm;

assign work = cnt != 0 || norm || dcnt != 0 || dfix;

// ---- divide: 32 by 16 bits, one bit per clock ----
reg  [31:0] num;
reg  [16:0] rem;
reg  [15:0] den;
reg   [5:0] dcnt;
reg         nneg, dneg, dfix;
wire [16:0] rs = {rem[15:0], num[31]};
wire [16:0] df = rs - {1'b0, den};

wire signed [31:0] prod = $signed(mq) * $signed(d);

always @(posedge clk) begin
	if (tick && busy != 0) busy <= busy - 1'd1;

	if (cnt != 0) begin
		cnt <= cnt - 1'd1;
		if (left) begin
			sr0 <= arith ? ac[14] : ac[15];
			if (ac[15] != ac[14]) sr7 <= 1;
			{ac, mq} <= {arith ? ac[15] : ac[14], ac[13:0], mq, 1'b0};
		end
		else begin
			sr0 <= mq[0];
			{ac, mq} <= {arith & ac[15], ac, mq[15:1]};
		end
	end
	else if (norm) begin
		if (ac[15] != ac[14] || {ac[14:0], mq} == 0 || {ac, mq} == 32'hc0000000 || sc == 31) norm <= 0;
		else begin {ac, mq} <= {ac[14:0], mq, 1'b0}; sc <= sc + 1'd1; busy <= busy + 1'd1; end
	end
	sr6 <= (dcnt != 0 || dfix) ? sr6 : ac[15];

	if (dcnt != 0) begin
		dcnt <= dcnt - 1'd1;
		num  <= {num[30:0], ~df[16]};
		rem  <= df[16] ? rs : df;
		if (dcnt == 1) dfix <= 1;
	end
	else if (dfix) begin
		dfix <= 0;
		mq <= (nneg ^ dneg) ? -num[15:0] : num[15:0];
		ac <= nneg ? -rem[15:0] : rem[15:0];
		sr7 <= num[31:16] != 0 || (num[15] && !((nneg ^ dneg) && num[14:0] == 0));
		sr6 <= (num[15:0] != 0) & (nneg ^ dneg);
	end

	if (sel && we) case (a)
		0: if (d == 0) sr7 <= 1;                        // overflow, AC and MQ stay
		else begin
			nneg <= ac[15]; dneg <= d[15]; rem <= 0; dcnt <= 32; busy <= 42;
			num <= ac[15] ? -acmq : acmq; den <= d[15] ? -d : d; sr0 <= 0;
		end
		1: ac <= d;
		2: begin mq <= d; ac <= {16{d[15]}}; end
		3: begin {ac, mq} <= prod; busy <= 40; sr0 <= 0; sr7 <= 0; end
		4: begin sc <= d[5:0]; sr0 <= d[8]; sr7 <= d[15]; end
		5: begin norm <= 1; sc <= 0; busy <= 1; sr0 <= 0; sr7 <= 0; end
		default: begin
			arith <= a[0]; left <= !d[5]; cnt <= d[5] ? 6'd0 - d[5:0] : d[5:0]; sr7 <= 0; sc <= 0;
			busy <= d[5] ? (6'd0 - d[5:0]) + ((6'd0 - d[5:0]) >> 2) : d[5:0] + (d[5:0] >> 2);
		end
	endcase
	if (reset) begin busy <= 0; cnt <= 0; norm <= 0; dcnt <= 0; dfix <= 0; end
end

endmodule
