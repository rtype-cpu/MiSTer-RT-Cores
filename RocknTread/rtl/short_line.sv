// Shorter picture: additional functionality, not on the original board.
//
// The 320 dots of a line take 53.3 us, more than many arcade tubes show. With
// this on, every line is stored and sent one line later in less time, in the
// middle of its old place:
//   1   6 %  7.5 clocks a dot (7 and 8 in turn)
//   2  12 %  7 clocks a dot
//   3  16 %  6 2/3 clocks a dot (7, 7 and 6 in turn)
// The horizontal sync, the length of the lines and the number of lines stay as
// they are; the vertical sync and blanking come one line later, with the
// picture. Off, all signals pass one clock later and otherwise unchanged.
//
// Every line starts and ends on the normal dot grid, where the dot enable goes
// over from one spacing to the other. Eight dark dots follow the 320 with the
// same spacing, because the framework's video output is some dots behind.
module short_line (
	input  logic         clk,             // 48 MHz
	input  logic [1:0]   want,
	input  logic         std,             // 320 dots of 8 clocks: anything else passes unchanged

	input  logic         ce_in,           // first clock of a dot, with that dot's signals
	input  logic         hb_in, vb_in, hs_in, vs_in,
	input  logic [14:0]  c_in,            // red, green, blue

	output logic         ce, hb, vb, hs, vs,
	output logic [14:0]  c
);
	logic [1:0]  size = 0;                // taken between two dark lines, away from the vertical sync
	logic        hb_d = 1;                // blanking of the last dot
	logic        vb_l = 1, vs_l = 0;      // of the line coming in
	logic        vb_o = 1, vs_o = 0;      // of the line before
	logic        wb = 0;                  // line store being written, the other one is sent
	logic [8:0]  wx = 0;
	logic [11:0] t = 0;                   // clocks since the line's first dot
	wire line = ce_in && hb_d && !hb_in;  // first dot of a line
	always_ff @(posedge clk) begin
		if (ce_in) begin
			hb_d <= hb_in;
			wx   <= hb_in ? 9'd0 : wx + 9'd1;
			if (hb_in && !hb_d) wb <= ~wb;
		end
		t <= line ? 12'd1 : (&t) ? t : t + 12'd1;
		if (line) begin
			vb_l <= vb_in; vs_l <= vs_in; vb_o <= vb_l; vs_o <= vs_l;
			if (!std) size <= 0;
			else if (vb_in && vb_l && !vs_in && !vs_l) size <= want;
		end
	end

	logic        run = 0;                 // dots are being sent
	logic [8:0]  rd = 0;                  // the next one
	(* ramstyle = "M10K, no_rw_check" *) logic [14:0] store [0:1023];
	logic [14:0] q;
	always_ff @(posedge clk) begin
		if (ce_in && !hb_in) store[{wb, wx}] <= c_in;
		q <= store[{~wb, rd}];
	end

	logic [3:0]  d = 0;                   // clocks since the last one
	logic [1:0]  m3 = 0;                  // its number, modulo 3
	logic [3:0]  len;                     // its clocks
	wire         last = (rd == 9'd328);
	always_comb case (size)
		2'd1:    len = last ? 4'd12 : rd[0] ? 4'd7 : 4'd8;
		2'd2:    len = 4'd7;
		default: len = last ? 4'd10 : (rd == 9'd319 || rd == 9'd320) ? 4'd8 : (m3 == 2) ? 4'd6 : 4'd7;
	endcase
	// on the normal grid: 10, 20 or 27 dots in, and 318, 307 or 301 dots in when it ends
	wire [11:0]  start = (size == 1) ? 12'd80 : (size == 2) ? 12'd160 : 12'd216;
	wire         go    = (size != 0) && !run && (t == start);
	wire         step  = run && (d == len - 4'd1);
	wire         send  = go || (step && !last);
	always_ff @(posedge clk) begin
		d <= (go || step) ? 4'd0 : d + 4'd1;
		if (go) begin run <= 1; m3 <= 0; end
		else if (step) begin
			m3 <= (m3 == 2) ? 2'd0 : m3 + 2'd1;
			if (last) run <= 0;
		end
		if (send) rd <= rd + 9'd1; else if (!run) rd <= 0;
	end

	initial begin {ce, hb, vb, hs, vs} = 5'b01100; c = 0; end
	always_ff @(posedge clk) begin
		if (size == 0) begin
			{ce, hb, vb, hs, vs} <= {ce_in, hb_in, vb_in, hs_in, vs_in}; c <= c_in;
		end else begin
			ce <= run ? step : ce_in;
			hb <= send ? (rd >= 9'd320) : (run && !last) ? hb : 1'b1;
			c  <= send ? (rd >= 9'd320 ? 15'd0 : q) : (run && !last) ? c : 15'd0;
			vb <= line ? vb_l : vb_o;
			vs <= line ? vs_l : vs_o;
			hs <= hs_in;
		end
	end
endmodule
