//============================================================================
//  Cosmic Chasm: refresh processor (game processor board, sheets 2, 4, 5)
//
//  Reads the drawing list out of the 68000's RAM. It takes the bus from the
//  68000 for its fetches and gives it back while a line is drawn. This
//  module has the board's timing; what is drawn goes as a stream of
//  instruction words to the plotter, which works on its own time.
//
//  In 6 MHz clocks: 6 for a fetch (4 with the address strobe on, 2 off), one for
//  each step of a line, and 31 (U1, U2) for the beam to settle after a line.
//
//  A start sets the outputs of the address counters aside (pull-ups RP11, RP12),
//  so the first word comes from FFFFFE. The game keeps a JUMP to the list there.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Each line of the picture takes 31 clocks more for the beam to settle, from the schematics
// (sheet 2, U1 and U2); MAME does not model this.
//
// The first word of a list comes from FFFFFE, from the schematics (pull-ups RP11 and RP12);
// this differs from MAME, which starts at FFB000.
//
// The 68000 gives its bus away for every fetch of the list, from the schematics; MAME does not
// model this.
module refresh
(
	input             clk,
	input             ce,             // 6 MHz
	input             reset,
	input             as_mame,        // simulation: MAME's timing, only the steps of the lines take time

	input             start,          // one clock each
	input             irq_clr,
	output reg        irq,
	output            running,

	output reg        br_n, bgack_n,
	input             bg_n, bus_idle,

	output reg [15:0] ra,             // word address in the 128K bytes from FE0000
	input      [15:0] rd,

	output reg [15:0] w,              // instruction words
	output reg        w_we
);

localparam IDLE = 0, REQ = 1, OWN = 2, FETCH = 3, DRAW = 4;
reg  [2:0] st;
reg  [2:0] n;
reg [12:0] len;
reg [15:0] pc;
reg        first;                     // the next fetch is the one from FFFFFE
reg        ended;                     // the plotter knows that the picture is complete

assign running = st != IDLE;
always @* ra = first ? 16'hFFFF : pc;

wire [3:0] op = {1'b0, rd[14:12]};
wire       fetch_go = as_mame ? 1'b1 : ce;

always @(posedge clk) begin
	w_we <= 0;
	if (irq_clr) irq <= 0;

	case (st)
	REQ: if (as_mame) begin st <= FETCH; n <= 0; end
	else begin
		if (ce) br_n <= 0;
		if (~br_n & ~bg_n & bus_idle) begin bgack_n <= 0; br_n <= 1; st <= OWN; n <= 0; end
	end
	OWN: if (ce) begin                                  // two flip flops until the address strobe
		n <= n + 1'd1;
		if (n == 1) begin st <= FETCH; n <= 0; end
	end
	FETCH: if (fetch_go) begin
		n <= n + 1'd1;
		if (n == 3) begin
			first <= 0; pc <= pc + 1'd1;
			case (op)
			0: begin st <= IDLE; irq <= 1; bgack_n <= 1; w <= 0; w_we <= ~ended; ended <= 1; end
			1: pc <= {rd[11:0], 4'd0};
			7: begin len <= rd[11:0] + (as_mame ? 13'd0 : 13'd31); w <= rd; w_we <= 1; ended <= 0; end
			default: begin w <= rd; w_we <= 1; ended <= 0; end
			endcase
			if (op == 7) begin st <= DRAW; n <= 0; end
		end
		if (n == 5) n <= 0;
	end
	DRAW: begin
		if (ce) begin
			bgack_n <= 1;
			if (len != 0) len <= len - 1'd1;
			if (len <= 1) st <= REQ;
		end
		else if (as_mame & len == 0) st <= REQ;
	end
	default: ;
	endcase

	if (start) begin
		first <= 1;
		if (~running) begin st <= REQ; n <= 0; end
		if (~ended) begin w <= 0; w_we <= 1; ended <= 1; end   // cut short: what was drawn so far is this picture
	end

	if (reset) begin st <= IDLE; irq <= 0; br_n <= 1; bgack_n <= 1; first <= 0; ended <= 1; n <= 0; len <= 0; pc <= 0; end
end
endmodule
