//
// 8259 interrupt controller, alone in its system, as this board uses it: edge triggered, fixed priorities (0 first),
// fully nested, 8086 vectors. The rotating priorities, the poll command and the level mode are not there.
//
module pic8259
(
	input            clk,
	input            ce,
	input            reset,
	input            sel,         // one clock for each access
	input            we,
	input            a0,
	input      [7:0] din,
	output reg [7:0] dout,

	input      [7:0] ir,
	output reg       intr,
	input            ack,         // one clock at the end of an acknowledge cycle
	output     [7:0] vector
);
reg [7:0] irr = 0, isr = 0, imr = 0, ir_old = 0;
reg [4:0] base = 0;
reg       auto_eoi = 0, need4 = 0, rd_isr = 0, second = 0;
reg [1:0] step = 0;               // 0 = operation, 1 = ICW2 next, 2 = ICW3 next, 3 = ICW4 next
reg       single = 0;
reg [2:0] cur = 0;

function [2:0] lowest(input [7:0] v);
	casez (v)
		8'b???????1: lowest = 0; 8'b??????10: lowest = 1; 8'b?????100: lowest = 2; 8'b????1000: lowest = 3;
		8'b???10000: lowest = 4; 8'b??100000: lowest = 5; 8'b?1000000: lowest = 6; default: lowest = 7;
	endcase
endfunction

wire [7:0] want = irr & ~imr;
wire       any  = |want && (isr == 0 || lowest(want) < lowest(isr));
assign vector = {base, cur};
always @* dout = a0 ? imr : rd_isr ? isr : irr;

always @(posedge clk) if (ce) begin
	ir_old <= ir;
	// a request that ends before it is acknowledged is lost, as in the chip
	irr  <= (irr | (ir & ~ir_old)) & ir;
	intr <= any;

	if (ack) begin
		second <= ~second;
		if (~second) begin
			cur <= any ? lowest(want) : 3'd7;
			if (any) begin
				isr[lowest(want)] <= 1;
				irr[lowest(want)] <= 0;
			end
		end
		else if (auto_eoi) isr[cur] <= 0;
	end

	if (sel & we) begin
		if (~a0 & din[4]) begin                // ICW1
			step <= 1; single <= din[1]; need4 <= din[0];
			imr <= 0; isr <= 0; irr <= 0; rd_isr <= 0; second <= 0;
			if (~din[0]) auto_eoi <= 0;
		end
		else if (~a0 & ~din[3]) begin          // OCW2
			case (din[7:5])
				3'b001: isr[lowest(isr)] <= 0;
				3'b011: isr[din[2:0]] <= 0;
				default: ;
			endcase
		end
		else if (~a0) begin if (din[1]) rd_isr <= din[0]; end
		else case (step)
			0: imr <= din;
			1: begin base <= din[7:3]; step <= ~single ? 2'd2 : need4 ? 2'd3 : 2'd0; end
			2: step <= need4 ? 2'd3 : 2'd0;
			3: begin auto_eoi <= din[1]; step <= 0; end
		endcase
	end
	if (reset) begin
		irr <= 0; isr <= 0; imr <= 0; step <= 0; second <= 0; intr <= 0; rd_isr <= 0; auto_eoi <= 0; ir_old <= 8'hFF;
	end
end
endmodule
