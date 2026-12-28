//============================================================================
//  8156: 256 bytes of RAM, three input ports, timer
//
//  The ports are inputs only and the handshake modes are left out: the board
//  never uses them as outputs.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module i8156
(
	input             clk,
	input             reset,

	input       [7:0] a,
	input       [7:0] din,
	input             mem_wr,     // RAM write
	input             io_wr,      // register write, a[2:0]
	input             io_rd,      // register read, one clk
	output      [7:0] ram_q,      // one clk after the address
	output reg  [7:0] io_q,

	input       [7:0] pa,
	input       [7:0] pb,
	input       [5:0] pc,

	input             tce,        // timer input clock
	output            tstart,     // the timer starts with this write
	output reg        to          // timer output
);

wire [7:0] nc;
dpram #(8, 8) ram(.clk(clk), .a_addr(a), .a_din(din), .a_we(mem_wr), .a_dout(ram_q), .b_addr(8'd0), .b_dout(nc));

reg [13:0] len;                   // programmed length and mode
reg  [1:0] mode;
reg [13:0] cnt;                   // clocks left of this round
reg [13:0] now_len;               // values of the round that runs
reg  [1:0] now_mode;
reg        run, stop_tc, tc;

assign tstart = io_wr & a[2:0] == 0 & din[7:6] == 3 & ~run;

always @(*) case(a[2:0])
	0:       io_q = {1'b0, tc, 6'd0};
	1:       io_q = pa;
	2:       io_q = pb;
	3:       io_q = {2'b11, pc};
	4:       io_q = cnt[7:0];
	5:       io_q = {now_mode, cnt[13:8]};
	default: io_q = 8'hFF;
endcase

always @(posedge clk) begin
	if(io_rd & a[2:0] == 0) tc <= 0;

	if(run & tce) begin
		if(cnt == 1) begin
			tc <= 1;
			to <= 1;
			if(~now_mode[0] | stop_tc) run <= 0;
			cnt      <= len;
			now_len  <= len;
			now_mode <= mode;
		end
		else begin
			cnt <= cnt - 1'd1;
			// low in the second half, or only in the last clock
			if(now_mode[1] ? cnt == 2 : (cnt - 1'd1) == now_len[13:1]) to <= 0;
		end
	end

	if(io_wr) case(a[2:0])
		0: case(din[7:6])
			1: begin run <= 0; to <= 1; end
			2: stop_tc <= 1;
			3: begin
				stop_tc <= 0;
				if(~run & |len[13:1]) begin
					run      <= 1;
					to       <= 1;
					cnt      <= len;
					now_len  <= len;
					now_mode <= mode;
				end
			end
			default: ;
		endcase
		4: len[7:0] <= din;
		5: {mode, len[13:8]} <= din;
		default: ;
	endcase

	if(reset) begin
		run <= 0; stop_tc <= 0; tc <= 0; to <= 1;
		len <= 0; mode <= 0; cnt <= 0; now_len <= 0; now_mode <= 0;
	end
end

endmodule
