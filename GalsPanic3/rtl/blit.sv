//============================================================================
//  Picture unpacker of one GRAP2 chip
//
//  Reads a run-length coded picture from the ROMs and writes it to the
//  picture memory of its layer.
//    code 80-FF: (code & 7F) + 1 different bytes follow
//    code 00-7F: the next byte (code + 1) times
//
//  Registers, found by reading the game's program:
//    18,1A  ROM address (byte)
//    1C     bits 8-0 first line,  13-12 height 64 << n, 15 upwards
//    1E     bits 8-0 first pixel, 13-12 width  64 << n, 15 to the left
//    16     writing 1 to bit 0 starts, reading bit 0 = busy
//  With these sizes every packed picture of the game ends exactly where the
//  next one begins. (MAME ignores the sizes and always writes to the end of the
//  memory.)
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module blit #(parameter [1:0] LAYER = 0)
(
	input              clk,
	input              reset,

	input              start,
	input       [23:0] src,
	input       [15:0] ypar,
	input       [15:0] xpar,
	output             busy,

	// picture ROMs, 8 words at a time
	output reg         rd_req = 0,
	output reg  [23:0] rd_addr,      // SDRAM word
	input              rd_ack,
	input              rd_valid,
	input       [15:0] rd_data,

	// picture memory, 8 words at a time
	output reg         wr_req = 0,
	output reg  [23:0] wr_addr,
	output      [15:0] wr_data,
	output       [1:0] wr_mask,
	input        [2:0] wr_idx,
	input              wr_ack
);

reg        run = 0;
reg        primed;                        // the first 16 bytes are there
reg        first;                         // nothing asked for yet
reg  [8:0] x, y, x0, xleft, yleft, wm1;
reg        xdir, ydir;

function [8:0] size(input [1:0] n);
	size = (9'd64 << n) - 9'd1;           // 512 - 1 also fits
endfunction

// ---- packed bytes: 32 words, filled 8 at a time ----
reg [15:0] fifo[0:31];
reg  [5:0] wp;                            // words written
reg  [6:0] rp;                            // bytes read
reg  [5:0] asked;                         // words asked for
reg [19:0] page;                          // next group of 16 bytes
reg  [4:0] pending = 0;                   // words still to come
always @(posedge clk) if (rd_valid) fifo[wp[4:0]] <= rd_data;

wire [5:0] used  = asked - rp[6:1];
wire       have1 = (wp != rp[6:1]);
wire [5:0] rw1   = rp[6:1] + 6'd1;
wire       have2 = have1 && (~rp[0] || (wp != rw1));
wire [15:0] w0 = fifo[rp[5:1]], w1 = fifo[rw1[4:0]];
wire [7:0] b0 = rp[0] ? w0[15:8] : w0[7:0];
wire [7:0] b1 = rp[0] ? w1[7:0]  : w0[15:8];

// the last megabyte of the 16 MB space is a separate pair of ROMs, see the loader
function [22:0] where(input [23:4] a);
	where = a[23] ? {4'b0101, a[19:4], 3'd0} : {1'b1, a[22:4], 3'd0};
endfunction

// ---- unpacker, one pixel per clock ----
reg  [7:0] cnt;                           // pixels left of this code
reg        lit;
reg  [7:0] val;
wire       full;                          // the block can't take the pixel
wire       got  = (cnt != 0) && (!lit || have1);
wire       put  = run && got && !full;
wire [7:0] pix  = lit ? b0 : val;
wire       code = run && primed && (cnt == 0) && have2;
wire       last = (xleft == 0) && (yleft == 0);

// ---- blocks of 16 pixels ----
reg [127:0] blk, out;
reg  [15:0] msk, omsk;
reg  [13:0] blk_at;
reg         blk_on = 0;
wire [13:0] at    = {y, x[8:4]};
wire        other = blk_on && (at != blk_at);
assign full = other && wr_req;
wire        flush = (other && got && run) || (!run && blk_on);

assign wr_data = out[{wr_idx, 4'd0} +: 16];
assign wr_mask = omsk[{wr_idx, 1'b0} +: 2];
assign busy    = run | blk_on | wr_req | rd_req | (pending != 0);

always @(posedge clk) begin
	if (rd_ack) begin rd_req <= 0; pending <= pending + 5'd8 - rd_valid; end
	else if (rd_valid) pending <= pending - 1'd1;
	if (rd_valid) begin wp <= wp + 1'd1; if (wp == 7) primed <= 1; end
	if (wr_ack) wr_req <= 0;

	if (code) begin
		cnt <= {1'b0, b0[6:0]} + 1'd1; lit <= b0[7]; val <= b1;
		rp  <= rp + (b0[7] ? 7'd1 : 7'd2);
	end
	if (put) begin
		cnt <= cnt - 1'd1;
		if (lit) rp <= rp + 1'd1;
		x <= xdir ? x - 1'd1 : x + 1'd1;
		xleft <= xleft - 1'd1;
		if (xleft == 0) begin
			x <= x0; xleft <= wm1;
			y <= ydir ? y - 1'd1 : y + 1'd1;
			yleft <= yleft - 1'd1;
		end
		if (last) run <= 0;
	end

	if (flush && !wr_req) begin
		out <= blk; omsk <= msk; wr_req <= 1; blk_on <= 0; msk <= 0;
		wr_addr <= {1'b1, LAYER[0], 4'd0, LAYER[1], blk_at, 3'd0};
	end
	if (put) begin
		blk_on <= 1; blk_at <= at;
		blk[{x[3:0], 3'd0} +: 8] <= pix;
		msk <= ((flush | ~blk_on) ? 16'd0 : msk) | (16'd1 << x[3:0]);
	end

	if (run && !rd_req && !rd_ack && (first || used <= 6'd24)) begin
		rd_req <= 1; first <= 0; rd_addr <= {1'b0, where(page)};
		page <= page + 1'd1; asked <= asked + 6'd8;
	end

	if (start && !busy) begin
		run <= 1; cnt <= 0;
		x <= xpar[8:0]; x0 <= xpar[8:0]; y <= ypar[8:0];
		xdir <= xpar[15]; ydir <= ypar[15];
		wm1 <= size(xpar[13:12]); xleft <= size(xpar[13:12]); yleft <= size(ypar[13:12]);
		page <= src[23:4]; primed <= 0; first <= 1; wp <= 0; asked <= 0; rp <= {3'd0, src[3:0]};
		blk_on <= 0; msk <= 0;
	end
	if (reset) begin run <= 0; blk_on <= 0; end
end

endmodule
