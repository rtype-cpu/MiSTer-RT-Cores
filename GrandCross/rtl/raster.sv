// Picture timing.
//
// The games write it once to D80040-D80052: 448 dots a line with 32, 56 and
// 40 dots around the 320 shown, 268 lines with 16, 12 and 16 around the 224
// shown. The dot clock is the board's 14.31818 MHz / 2, so a line takes
// 62.6 us (15.98 kHz) and a picture 16.77 ms (59.63 Hz). The order used here
// is sync, back porch, picture, front porch.
//
// The shown part comes first in both counters.
module raster #(
	parameter int DIV = 7,             // clocks a dot
	parameter int HT  = 448,
	parameter int VT  = 268,
	parameter int LEAD = 2,            // the raster interrupt comes this many lines before its line is shown
	parameter int LAG  = 0             // simulation: picture this many lines later, all events as they were
) (
	input  logic        clk,           // 50.11 MHz
	input  logic [3:0]  hpos,          // 0 = the board's timing
	output logic        ce_end,        // last clock of a dot
	output logic [9:0]  hcnt,
	output logic [8:0]  vcnt,
	output logic        hblank, vblank, hsync, vsync,
	output logic        line_start,    // line buffers swap
	output logic [8:0]  fetch_line,    // the line to prepare from line_start on
	output logic        fetch_on,
	output logic        vblank_ev,
	output logic        raster_ev
);
	localparam int HD = 320, VD = 224, HFP = 40, HS = 32, VFP = 16, VS = 16;
	logic [2:0] div;
	wire tick = div == 3'(DIV - 1);
	wire h_last = hcnt == 10'(HT - 1), v_last = vcnt == 9'(VT - 1);
	assign ce_end = tick;
	initial begin hcnt = 0; vcnt = 9'd224; div = 0; end   // never reset: the monitor keeps its sync
	wire [8:0] v_next = v_last ? 9'd0 : vcnt + 9'd1;
	wire [9:0] v_ras  = {1'b0, v_next} + 10'(LEAD);
	wire [9:0] v_two  = {1'b0, vcnt} + 10'(2 - LAG);
	always_ff @(posedge clk) begin
		line_start <= 0; vblank_ev <= 0; raster_ev <= 0;
		div <= tick ? 3'd0 : div + 3'd1;
		if (tick) begin
			hcnt <= h_last ? 10'd0 : hcnt + 10'd1;
			if (hcnt == 10'(HD - 1)) line_start <= 1;
			if (h_last) begin
				vcnt <= v_next;
				vblank_ev <= v_next == 9'(VD);
				raster_ev <= (v_ras < 10'(VD)) || (v_ras >= 10'(VT));
			end
		end
	end
	assign hblank = hcnt >= 10'(HD);
	assign vblank = vcnt >= 9'(VD + LAG) || vcnt < 9'(LAG);
	// An earlier sync moves the picture on. A new position waits for the end of
	// the last shown line, so it can't cut a sync pulse in two.
	logic [9:0] hs_a = 10'(HD + HFP);
	always_ff @(posedge clk) if (tick && h_last && v_next == 9'(VD)) hs_a <= 10'(HD + HFP) - {{5{hpos[3]}}, hpos, 1'b0};
	assign hsync  = hcnt >= hs_a && hcnt < hs_a + 10'(HS);
	assign vsync  = vcnt >= 9'(VD + VFP) && vcnt < 9'(VD + VFP + VS);
	assign fetch_line = 9'(v_two >= 10'(VT) ? v_two - 10'(VT) : v_two);
	assign fetch_on   = fetch_line < 9'(VD);
endmodule
