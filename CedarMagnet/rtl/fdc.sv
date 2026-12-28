//
// SAB 2797 with a drive and its disk, as far as the programs use it: restore, seek, read and write of
// sectors one after another, stop. The disk is in the SDRAM, 80 tracks, 2 sides, 6 sectors of 1024 bytes
// with the numbers 200 to 205. Bytes come as fast as the program takes them.
//
// One sector of every disk is damaged on purpose: its number is at 333 of the first sector, it begins
// with the low byte of that number and ends early with a CRC error. The programs look for it.
//
module fdc
(
	input             clk, reset,
	input             wr, rd_end,     // one clock
	input       [1:0] addr,
	input       [7:0] din,
	output reg  [7:0] dout,
	input       [9:0] bad_block,

	output reg        mem_req,        // one clock
	output reg        mem_we,
	output     [19:0] mem_addr,
	output reg  [7:0] mem_din,
	input       [7:0] mem_q,
	input             mem_ok,         // one clock, done
	output reg        saved           // one clock, a sector was written
);
reg  [7:0] cmd = 0, data = 0, track = 0, sector = 0;
reg        busy = 0, drq = 0, crc = 0, type1 = 1, side = 0;
reg  [9:0] pos = 0;
reg  [7:0] sec;                       // 0..5
wire       reading = cmd[7:5] == 3'b100, writing = cmd[7:5] == 3'b101;

// 12 sectors for each track
wire [10:0] block = {track[6:0], 3'd0} + {1'b0, track[6:0], 2'd0} + (side ? 11'd6 : 11'd0) + {8'd0, sec[2:0]};
wire        bad   = block == {1'b0, bad_block} & bad_block != 0;
assign mem_addr = {block[9:0], pos};

always @* case (addr)
	2'd0: dout = type1 ? {4'd0, crc, track == 0, 1'b1, busy} : {4'd0, crc, 1'b0, drq, busy};
	2'd1: dout = track;
	2'd2: dout = sector;
	2'd3: dout = data;
endcase

reg next_read = 0;
always @(posedge clk) begin
	mem_req <= 0; saved <= 0; next_read <= 0;

	if (wr) case (addr)
		2'd0: case (din[7:4])
			4'h0: begin cmd <= din; track <= 0; type1 <= 1; busy <= 0; crc <= 0; end
			4'h1: begin cmd <= din; track <= data; type1 <= 1; busy <= 0; crc <= 0; end
			4'h8, 4'h9: begin cmd <= din; side <= din[1]; sec <= sector - 8'd200; pos <= 0; type1 <= 0; busy <= 1; drq <= 0; crc <= 0; next_read <= 1; end
			4'hA, 4'hB: begin cmd <= din; side <= din[1]; sec <= sector - 8'd200; pos <= 0; type1 <= 0; busy <= 1; drq <= 1; crc <= 0; end
			default: begin cmd <= din; busy <= 0; drq <= 0; end
		endcase
		2'd1: track <= din;
		2'd2: sector <= din;
		2'd3: begin
			data <= din;
			if (writing & busy & drq) begin drq <= 0; mem_req <= 1; mem_we <= 1; mem_din <= din; end
		end
	endcase

	if (next_read & reading & busy) begin mem_req <= 1; mem_we <= 0; end
	if (rd_end & addr == 2'd3 & reading & busy & drq) begin
		drq <= 0; pos <= pos + 1'd1; next_read <= 1;
		if (&pos) begin
			sec <= sec + 1'd1;
			if (~cmd[4]) begin busy <= 0; next_read <= 0; end
		end
		if (bad & pos == 10'd511) begin busy <= 0; crc <= 1; next_read <= 0; end
	end
	if (mem_ok & busy) begin
		drq <= 1;
		if (reading) data <= bad & pos == 0 ? bad_block[7:0] : mem_q;
		else begin
			pos <= pos + 1'd1;
			if (&pos) begin
				saved <= 1; sec <= sec + 1'd1;
				if (~cmd[4]) begin busy <= 0; drq <= 0; end
			end
		end
	end
	if (reset) begin busy <= 0; drq <= 0; crc <= 0; type1 <= 1; track <= 0; cmd <= 0; end
end
endmodule
