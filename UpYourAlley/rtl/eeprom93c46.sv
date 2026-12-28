// 93C46 with 64 words of 16 bits
module eeprom93c46(
	input             clk,
	input             ms_ce,          // 7.159 MHz
	input             reset,
	input             cs, sk, di,
	output            dout,

	input             l_wr,           // byte access for loading and saving
	input       [6:0] l_a,
	input       [7:0] l_d,
	output reg  [7:0] l_q,
	output reg        changed         // one clock: the program has written
);
reg [15:0] mem[64];
initial for(int i=0;i<64;i++) mem[i] = 16'hffff;
typedef enum logic [2:0] {OFF,START,CMD,RD,DATA,FIN} st_t;
st_t st = OFF;
reg        cs_o = 0, sk_o = 0, locked = 1;
reg  [7:0] acc; reg [4:0] n; reg [16:0] sh; reg all;
reg [18:0] busy = 0;                  // writing takes time
reg  [6:0] fill = 0; reg [5:0] wa; reg [15:0] wd; reg we = 0; reg ld = 0;
wire       up = sk & ~sk_o;
wire [7:0] c = {acc[6:0],di};
reg [15:0] rdq;
wire [15:0] sd = {sh[14:0],di};
assign dout = st == RD ? sh[16] : st == START ? busy == 0 : 1'b1;
always @(posedge clk) begin
	cs_o <= cs; sk_o <= sk; we <= 0; changed <= 0; ld <= 0;
	if(busy != 0 && ms_ce) busy <= busy - 1'd1;
	if(we) mem[wa] <= wd;
	if(fill[6]) begin we <= 1; wa <= fill[5:0]; fill <= fill[5:0] == 6'd63 ? 7'd0 : fill + 1'd1; end
	rdq <= mem[acc[5:0]];
	if(ld) sh[15:0] <= rdq;
	if(up) case(st)
		START: if(di && busy == 0) begin st <= CMD; acc <= 0; n <= 0; end
		CMD: begin
			acc <= c; n <= n + 1'd1;
			if(n == 5'd7) begin
				n <= 0; sh <= 0; all <= 0;
				case(c[7:6])
					2'd2: begin st <= RD; end
					2'd1: st <= DATA;
					2'd3: if(locked) st <= OFF; else begin st <= FIN; we <= 1; wa <= c[5:0]; wd <= 16'hffff; busy <= 19'd7159; changed <= 1; end
					2'd0: case(c[5:4])
						2'd0: begin locked <= 1; st <= OFF; end
						2'd3: begin locked <= 0; st <= OFF; end
						2'd1: begin st <= DATA; all <= 1; end
						2'd2: if(locked) st <= OFF; else begin st <= FIN; fill <= 7'h40; wd <= 16'hffff; busy <= 19'd57273; changed <= 1; end
					endcase
				endcase
			end
		end
		RD: begin n <= n == 5'd16 ? n : n + 1'd1; if(n == 0) sh <= {rdq,1'b1}; else sh <= {sh[15:0],1'b1}; end
		DATA: begin
			sh <= {1'b0,sd}; n <= n + 1'd1;
			if(n == 5'd15) begin
				if(locked) st <= OFF;
				else begin st <= FIN; wd <= sd; changed <= 1; if(all) begin fill <= 7'h40; busy <= 19'd57273; end else begin we <= 1; wa <= acc[5:0]; busy <= 19'd12528; end end
			end
		end
		default: ;
	endcase
	if(cs & ~cs_o) begin if(st == OFF) st <= START; end
	if(~cs & cs_o) st <= OFF;
	l_q <= l_a[0] ? mem[l_a[6:1]][7:0] : mem[l_a[6:1]][15:8];
	if(l_wr) begin if(l_a[0]) mem[l_a[6:1]][7:0] <= l_d; else mem[l_a[6:1]][15:8] <= l_d; end
	if(reset) begin st <= OFF; locked <= 1; busy <= 0; fill <= 0; cs_o <= 0; sk_o <= 0; end
end
endmodule
