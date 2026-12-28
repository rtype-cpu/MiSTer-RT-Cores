// Intel 8259 interrupt controller, as far as an 8085 board with a single controller needs it:
// edge triggered inputs, fixed priority, masks, CALL vectors, normal and specific end of interrupt, IRR/ISR reads.
module i8259
(
	input  logic       clk,
	input  logic       rst,
	input  logic       a0,
	input  logic [7:0] din,
	input  logic       wr_stb,
	output logic [7:0] dout,
	input  logic [7:0] ir,
	output logic       intr,
	input  logic       inta_stb,   // end of each acknowledge read
	output logic [7:0] inta_data
);

logic [7:0] old, edges, isr, imr;
logic [2:0] base;                  // A7-A5
logic       int4, ltim, want2, read_isr;
logic [1:0] n;
logic [2:0] level;
logic [7:0] page;

wire [7:0] irr = edges & ir;       // a request that goes away is forgotten
wire [7:0] req = irr & ~imr;

function automatic logic [3:0] first(input logic [7:0] v);
	first = 8;
	for (int i = 7; i >= 0; i--) if (v[i]) first = 4'(i);
endfunction

wire [3:0] rq = first(req), sv = first(isr);
assign intr = rq < sv;
assign dout = a0 ? imr : read_isr ? isr : irr;

wire [2:0] lev = (n == 0) ? (intr ? rq[2:0] : 3'd7) : level;
always_comb case (n)
	0:       inta_data = 8'hCD;
	1:       inta_data = int4 ? {base, level, 2'b00} : {base[2:1], level, 3'b000};
	default: inta_data = page;
endcase

always_ff @(posedge clk) begin
	old <= ir;
	edges <= (edges | (ltim ? ir : (ir & ~old))) & (ltim ? ir : 8'hFF);
	for (int i = 0; i < 8; i++) if (!ir[i]) edges[i] <= 0;
	if (inta_stb) begin
		n <= (n == 2) ? 2'd0 : n + 2'd1;
		if (n == 0) begin
			level <= lev;
			if (intr) begin isr[lev] <= 1; edges[lev] <= 0; end
		end
	end
	if (wr_stb) begin
		if (!a0 && din[4]) begin
			base <= din[7:5]; int4 <= din[2]; ltim <= din[3]; want2 <= 1;
			imr <= 0; isr <= 0; edges <= 0; read_isr <= 0; n <= 0;
		end
		else if (!a0 && !din[3]) begin
			if (din[5]) begin
				if (din[6]) isr[din[2:0]] <= 0;
				else if (sv < 8) isr[sv[2:0]] <= 0;
			end
		end
		else if (!a0) begin if (din[1]) read_isr <= din[0]; end
		else if (want2) begin page <= din; want2 <= 0; end
		else imr <= din;
	end
	if (rst) begin
		old <= 8'hFF; edges <= 0; isr <= 0; imr <= 8'hFF; base <= 0; int4 <= 0; ltim <= 0; want2 <= 0; read_isr <= 0; n <= 0; level <= 0; page <= 0;
	end
end
endmodule
