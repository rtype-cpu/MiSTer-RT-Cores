// 93C46 serial memory, 64 words of 16 bits: the games' settings and scores.
// The words are kept high byte first, as in MAME's file.
module eeprom (
	input  logic        clk,           // 50.11 MHz
	input  logic        reset,
	input  logic        cs, sk, di,
	output logic        dout,
	output logic        changed,       // a word was written

	input  logic [5:0]  hps_a, input logic hps_we, input logic [15:0] hps_d, output logic [15:0] hps_q
);
	localparam int BUSY = 87699;       // 1.75 ms, as MAME
	logic [5:0]  a; logic [15:0] sh, q; logic we; logic [15:0] wd;
	ram8 #(.AW(6), .INIT(8'hff)) hi (.a_clk(clk), .a_addr(a), .a_we(we), .a_din(wd[15:8]), .a_dout(q[15:8]),
		.b_clk(clk), .b_addr(hps_a), .b_we(hps_we), .b_din(hps_d[7:0]), .b_dout(hps_q[7:0]));
	ram8 #(.AW(6), .INIT(8'hff)) lo (.a_clk(clk), .a_addr(a), .a_we(we), .a_din(wd[7:0]), .a_dout(q[7:0]),
		.b_clk(clk), .b_addr(hps_a), .b_we(hps_we), .b_din(hps_d[15:8]), .b_dout(hps_q[15:8]));

	typedef enum logic [2:0] {IDLE, START, CMD, READ, DATA, WAITCS, ALL} st_t;
	st_t st;
	logic        sk_d, cs_d, en, prog;
	logic [4:0]  n; logic [6:0] cmd; logic [16:0] busy;
	wire  up = sk && !sk_d;
	wire [7:0] c8 = {cmd, di};
	always_ff @(posedge clk) begin
		sk_d <= sk; cs_d <= cs; we <= 0; changed <= we;
		if (busy != 0) busy <= busy - 17'd1;
		if (reset) begin st <= IDLE; en <= 0; dout <= 1; busy <= 0; prog <= 0; end
		else if (st == ALL) begin                  // every word gets wd
			we <= 1; if (we) a <= a + 6'd1;
			if (we && a == 6'd63) begin we <= 0; st <= IDLE; end
		end else if (!cs) begin
			// a write starts when the chip is deselected
			if (cs_d && st == WAITCS && prog) begin
				if (n[0]) begin a <= 0; st <= ALL; end else begin we <= 1; st <= IDLE; end
				busy <= BUSY;
			end else if (!we) st <= IDLE;
			prog <= 0; dout <= 1;
		end else begin
			if (st == IDLE) st <= START;
			if (st == START) begin
				dout <= busy == 0;
				if (up && di && busy == 0) begin st <= CMD; n <= 0; end
			end
			if (up) case (st)
				CMD: begin
					cmd <= c8[6:0]; n <= n + 5'd1;
					if (n == 7) begin
						a <= c8[5:0]; n <= 0;
						case (c8[7:6])
							2'b10: begin st <= READ; dout <= 0; end
							2'b01: st <= DATA;
							2'b11: begin wd <= '1; prog <= en; st <= WAITCS; end
							2'b00: case (c8[5:4])
								2'b11: begin en <= 1; st <= WAITCS; end
								2'b00: begin en <= 0; st <= WAITCS; end
								2'b10: begin wd <= '1; n <= 1; prog <= en; st <= WAITCS; end
								2'b01: begin n <= 5'd16; st <= DATA; end
							endcase
						endcase
					end
				end
				READ: begin
					if (n[3:0] == 0) begin dout <= q[15]; sh <= {q[14:0], 1'b0}; a <= a + 6'd1; end
					else begin dout <= sh[15]; sh <= {sh[14:0], 1'b0}; end
					n <= n + 5'd1;
				end
				DATA: begin
					wd <= {wd[14:0], di}; n <= n + 5'd1;
					if (n[3:0] == 15) begin n <= {4'd0, n[4]}; prog <= en; st <= WAITCS; end
				end
				default: ;
			endcase
		end
	end
endmodule
