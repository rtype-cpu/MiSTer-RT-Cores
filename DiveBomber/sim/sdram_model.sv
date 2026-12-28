// SDRAM for the simulation: data, and a check of the command timing (clocks at 48 MHz)
// SPDX-License-Identifier: GPL-3.0-or-later
module sdram_model
(
	input             clk,
	input      [12:0] a,
	input       [1:0] ba,
	input             ras_n, cas_n, we_n, dqml, dqmh, oe,
	input      [15:0] din,
	output reg [15:0] dout,
	output reg [31:0] refreshes = 0,
	output reg [31:0] errors = 0
);

reg [15:0] mem[0:(1<<20)-1];        // bank, row (9 bits), column (9 bits)

reg [31:0] now = 1000;
reg        open[4];
reg [12:0] row[4];
reg [31:0] t_act[4], t_pre[4];      // last activate, moment the bank is ready again
reg [31:0] t_ref = 0;
reg        mode_ok = 0;
reg [12:0] mode = 0;                // what the core wrote into the mode register
reg        wr2 = 0;                 // second word of a written burst
reg [19:0] wa2;
reg [19:0] ra2;
reg        rd2 = 0;
integer i;
initial for (i = 0; i < 4; i = i + 1) begin open[i] = 0; t_act[i] = 0; t_pre[i] = 0; row[i] = 0; end

wire [19:0] at = {ba, row[ba][8:0], a[8:0]};

task fail(input integer n); begin
	errors <= errors + 1;
	if (errors < 10) $display("SDRAM error %0d at clock %0d bank %0d", n, now, ba);
end endtask

always @(posedge clk) begin
	now  <= now + 1;
	rd2  <= 0;
	wr2  <= 0;
	// Without A9 a write is as long as a read: the chip takes the next word from the bus as well, whatever is on it
	if (wr2) begin
		if (!dqml) mem[wa2][7:0]  <= oe ? din[7:0]  : 8'hEE;
		if (!dqmh) mem[wa2][15:8] <= oe ? din[15:8] : 8'hEE;
	end
	dout <= rd2 ? mem[ra2] : 16'hDEAD;
	case ({ras_n, cas_n, we_n})
		3'b011: begin                                                // activate
			if (open[ba] || now < t_pre[ba]) fail(1);
			if (now - t_act[ba] < 3) fail(2);                        // tRC 60 ns
			if (now - t_ref < 4) fail(3);                            // tRFC 66 ns
			if (!mode_ok) fail(4);
			if (a[12:9] != 0) fail(5);                               // the core uses 512 rows
			open[ba] <= 1; row[ba] <= a; t_act[ba] <= now;
		end
		3'b101: begin                                                // read, always with precharge
			if (!open[ba] || now - t_act[ba] < 1) fail(6);
			if (!a[10] || rd2) fail(7);
			dout <= mem[at];
			ra2  <= {at[19:1], ~at[0]};
			rd2  <= 1;
			open[ba] <= 0; t_pre[ba] <= now + 3;
		end
		3'b100: begin                                                // write
			if (!open[ba] || now - t_act[ba] < 1 || !oe || !a[10]) fail(8);
			if (!dqml) mem[at][7:0]  <= din[7:0];
			if (!dqmh) mem[at][15:8] <= din[15:8];
			wa2 <= {at[19:1], ~at[0]};
			wr2 <= !mode[9];
			open[ba] <= 0; t_pre[ba] <= now + 3;
		end
		3'b001: begin                                                // refresh
			for (i = 0; i < 4; i = i + 1) if (open[i] || now < t_pre[i]) fail(9);
			if (now - t_ref < 4) fail(10);
			t_ref <= now; refreshes <= refreshes + 1;
		end
		3'b000: begin
			if ({a[12:10], a[8:0]} != 12'h021) fail(11);              // CAS 2, two words in sequence
			mode    <= a;
			mode_ok <= 1;
		end
		3'b010: for (i = 0; i < 4; i = i + 1) open[i] <= 0;
		default: ;
	endcase
end

endmodule
