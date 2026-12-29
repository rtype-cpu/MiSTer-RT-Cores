//============================================================================
//  The two pictures of the sprite chips
//
//  The sprite chips draw into two pictures in turn. The program can switch the
//  clearing off, then a picture keeps what was drawn into it before (trails):
//  each one shows the sprites of every second time. The program knows this, it
//  waits two pictures after switching the clearing off.
//
//  sprites.sv has only the sprites drawn this time. While a picture is shown it
//  is also written to the SDRAM, and without clearing the one of two pictures
//  ago is read from there and lies below the new sprites.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module frames
(
	input             clk,
	input             reset,
	input             start,         // one clock, start of the vertical blanking
	input             swap,          // with start: the other picture (not while the game stands still)
	input             trail,         // with start: no clearing

	input             rd,            // the next pixel, line by line
	input      [15:0] top,           // new sprites, valid 3 clocks after rd
	output     [15:0] q,             // the same clock

	// 8 words at a time
	output reg        rd_req = 0,
	output     [23:0] rd_addr,
	input             rd_ack,
	input             rd_valid,
	input      [15:0] rd_data,
	output reg        wr_req = 0,
	output     [23:0] wr_addr,
	output     [15:0] wr_data,
	input       [2:0] wr_idx,
	input             wr_ack,

	output reg        late           // a pixel or a place for it was missing
);

reg         sel = 0;                          // picture of this time
reg         run = 0;                          // a start has been seen
reg         tr = 0;
reg   [2:0] rds = 0;
wire        now = rds[2] & run;
always @(posedge clk) begin
	rds <= {rds[1:0], rd};
	if (start) begin run <= 1; tr <= trail; if (swap) sel <= ~sel; end
	if (reset) begin run <= 0; tr <= 0; end
end

// ======== reading the old picture ========
reg  [13:0] fg;                               // groups of 8 pixels asked for
reg  [16:0] got, rp;                          // pixels arrived, shown
reg         wait8 = 0, stale = 0;             // words under way; they belong to the picture before
reg   [2:0] n = 0;
wire [16:0] ahead = {fg, 3'd0} - rp;
wire [15:0] old;
assign rd_addr = {1'b1, sel_r, 4'd1, 1'b0, at, 3'd0};
reg         sel_r;
reg  [13:0] at;
ram1r1w #(9, 16) in (.clk(clk), .we(rd_valid & ~stale), .wa(got[8:0]), .d(rd_data), .ra(rp[8:0]), .q(old));
always @(posedge clk) begin
	if (rd_ack) begin rd_req <= 0; wait8 <= 1; end
	if (rd_valid) begin
		n <= n + 1'd1; if (!stale) got <= got + 1'd1;
		if (n == 7) begin wait8 <= 0; stale <= 0; end
	end
	if (!rd_req && !rd_ack && !wait8 && run && tr && fg != 14'd9600 && ahead <= 17'd496) begin
		rd_req <= 1; at <= fg; sel_r <= sel; fg <= fg + 1'd1;
	end
	if (now) rp <= rp + 1'd1;
	if (start) begin
		fg <= 0; got <= 0; rp <= 0; rd_req <= rd_req & ~rd_ack;
		stale <= rd_req | (wait8 && !(rd_valid && n == 7));
	end
end

assign q = top[7:0] != 0 ? top : tr ? old : 16'd0;

// ======== writing the picture that is shown ========
reg  [16:0] wp = 0;                           // pixels shown
reg  [13:0] wg = 0;                           // groups written
reg         sel_w = 0;
reg         turn = 0;                         // the next picture begins
reg   [3:0] c = 0;                            // reading a group from the line memory
reg         load = 0;
reg   [2:0] c1;
reg         load1 = 0;
reg  [15:0] g[0:7];
wire [15:0] lq;
wire        more = wg != wp[16:3];
wire        quiet = !load && !load1 && !wr_req;
ram1r1w #(9, 16) out (.clk(clk), .we(now), .wa(wp[8:0]), .d(q), .ra({wg[5:0], c[2:0]}), .q(lq));
assign wr_addr = {1'b1, sel_w, 4'd1, 1'b0, wg, 3'd0};
assign wr_data = g[wr_idx];
always @(posedge clk) begin
	late <= 0;
	load1 <= load; c1 <= c[2:0];
	if (load1) g[c1] <= lq;
	if (load) begin c <= c + 1'd1; if (c == 7) load <= 0; end
	else if (load1) wr_req <= 1;
	else if (!wr_req && more) begin load <= 1; c <= 0; end
	if (wr_ack) begin wr_req <= 0; wg <= wg + 1'd1; load <= 0; end

	if (now) begin
		wp <= wp + 1'd1;
		if (turn || (tr && got <= rp) || wp[16:3] - wg >= 14'd63) late <= 1;
	end
	if (start) turn <= 1;
	else if (turn && !more && quiet) begin turn <= 0; wp <= 0; wg <= 0; sel_w <= sel; end
end

endmodule
