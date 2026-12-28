//
// Seta X1-010: 16 voices, each a sample from the ROM or a 128-byte wave with an envelope.
// Every voice gets one step per 512 clocks of the 16 MHz crystal (31.25 kHz).
//
module x1_010
(
	input             clk,          // 48 MHz
	input             reset,
	input             pause,

	input      [12:0] addr,
	input       [7:0] din,
	input             we,
	output      [7:0] q,

	output reg        rom_req,
	output reg [19:0] rom_addr,
	input       [7:0] rom_q,
	input             rom_ok,

	output reg signed [15:0] left, right,     // sum of sample x volume
	output reg        tick          // one clock, new sums
);

reg  [12:0] ba;
reg         bwe;
wire  [7:0] bq;
reg   [7:0] stat;
dpram #(13) ram (.clk(clk), .a_addr(addr), .a_din(din), .a_we(we), .a_q(q), .b_addr(ba), .b_din({stat[7:1], 1'b0}), .b_we(bwe & ~(we & addr == ba)),     // the processor's write wins
	 .b_q(bq));

reg  [15:0] key;                    // copy of the key bits
reg  [15:0] fresh;                  // keyed on again: starts from the beginning
reg  [23:0] pos [0:15], env [0:15];
reg   [3:0] ch;
reg   [6:0] t;                      // 96 clocks for each voice
reg   [7:0] r1, r2, r3, r4, r5;
reg  [23:0] p, e;
reg         touched;                // the processor wrote this voice's status meanwhile
wire        st_wr = we & addr[12:7] == 0 & addr[2:0] == 0;

wire [20:0] pcm_at  = {1'b0, r4, 12'd0} + {1'b0, p[23:4]};
wire [20:0] pcm_end = {9'h100 - {1'b0, r5}, 12'd0};
wire  [7:0] pcm_f   = stat[7] ? {1'b0, r2[7:1]} : r2;
wire [15:0] wav_f   = stat[7] ? {1'b0, r3, r2[7:1]} : {r3, r2};
reg   [7:0] vol;
reg signed [7:0] smp;
wire signed [12:0] ml = smp * $signed({1'b0, vol[7:4]}), mr = smp * $signed({1'b0, vol[3:0]});
reg signed [16:0] suml, sumr;
reg         stop, play;

always @(posedge clk) begin
	bwe <= 0; rom_req <= 0; tick <= 0;
	if (st_wr & ch == addr[6:3]) touched <= 1;

	if (~pause) begin
	t <= t + 1'd1;
	if (t == 95) begin t <= 0; ch <= ch + 1'd1; end
	case (t)
	0: begin ba <= {6'd0, ch, 3'd0}; touched <= 0; stop <= 0; play <= 0; end
	1: ba[2:0] <= 1;
	2: begin ba[2:0] <= 2; stat <= bq; p <= fresh[ch] ? 24'd0 : pos[ch]; e <= fresh[ch] ? 24'd0 : env[ch]; fresh[ch] <= 0; end
	3: begin ba[2:0] <= 3; r1 <= bq; end
	4: begin ba[2:0] <= 4; r2 <= bq; end
	5: begin ba[2:0] <= 5; r3 <= bq; end
	6: r4 <= bq;
	7: r5 <= bq;
	8: if (key[ch]) begin
		if (stat[1]) begin
			if (stat[2] & |e[23:17]) stop <= 1; else play <= 1;
			ba <= {r5[5:0], 7'd0} + {6'd0, e[16:10]};
		end else begin
			if (pcm_at >= pcm_end) stop <= 1; else begin play <= 1; rom_req <= 1; end
			rom_addr <= pcm_at[19:0];
		end
	end
	9:  ba <= {r1[4:0], 7'd0} + 13'h1000 + {6'd0, p[16:10]};
	10: vol <= stat[1] ? bq : r1;
	11: if (stat[1]) smp <= bq;
	12: if (stop & ~touched & ~st_wr) begin ba <= {6'd0, ch, 3'd0}; bwe <= 1; key[ch] <= 0; end
	88: if (play) begin
		suml <= suml + ml; sumr <= sumr + mr;
		pos[ch] <= p + (stat[1] ? {8'd0, wav_f} : {16'd0, pcm_f == 0 ? 8'd4 : pcm_f});
		env[ch] <= e + (stat[1] ? {16'd0, r4} : 24'd0);
	end
	90: if (ch == 15) begin left <= suml[15:0]; right <= sumr[15:0]; tick <= 1; suml <= 0; sumr <= 0; end
	default: ;
	endcase
	end
	if (rom_ok) smp <= rom_q;

	if (st_wr) begin
		key[addr[6:3]] <= din[0];
		if (din[0] & ~key[addr[6:3]]) fresh[addr[6:3]] <= 1;
	end
	if (reset) begin key <= 0; fresh <= 16'hFFFF; t <= 0; ch <= 0; suml <= 0; sumr <= 0; left <= 0; right <= 0; end
end

endmodule
