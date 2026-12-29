// Raster generator of the system controller (registers at BA0000).
// Sizes are written as 0x1000 - n. The dot clock is 48 MHz / 8, or / 6 with
// control bit 0. The active picture comes first in both counters.
//
// The settings are only taken when they give a usable 15 kHz picture: while
// starting up, the games write sizes one register at a time (and Rock'n
// Tread 2 a 487 line height), which a monitor should never be sent.
module crtc (
	input  logic        clk,          // 48 MHz
	input  logic        reset,
	input  logic        we,
	input  logic [3:0]  addr,         // word offset 0-8
	input  logic [15:0] din,
	input  logic        pause,        // added: hold the game, from one start of the blanking to a later one
	input  logic signed [4:0] hpos,   // added: dots the picture sits later in the line, by an earlier sync

	output logic        ce_pix,      // first clock of a dot
	output logic        ce_end,      // last clock of a dot
	output logic [9:0]  hcnt,
	output logic [8:0]  vcnt,
	output logic        hblank, vblank, hsync, vsync,
	output logic        line_start,   // first blank dot: line buffers swap
	output logic [8:0]  fetch_line,   // the line to prepare from line_start on
	output logic        fetch_on,
	output logic [9:0]  hdisp,
	output logic [8:0]  vdisp,
	output logic        vblank_ev,    // entering the first blank line
	output logic        field_ev,     // entering line 0 of every second frame
	output logic        copy_ev,      // sprite list is taken here
	output logic        held,         // the game stands still
	output logic        std           // 320 dots of 8 clocks, 384 to a line
);
	// When the sprite list is copied. 0: as the vertical blanking starts, like
	// Jaleco's MegaSystem 32, the nearest board with the same chips: there the
	// game rewrites the list after the copy, so sprites show one frame later
	// than the layers. This game's interrupt also rewrites it from about line 7
	// of the blanking on, and a copy near the end can catch a half-written list.
	// n > 0: n lines before the end of the blanking instead.
	parameter int COPY_LINES_BEFORE_END = 0;

	logic        div6;
	logic [11:0] w_hb, w_hd, w_hbp, w_hfp, w_vb, w_vd, w_vbp, w_vfp;
	function automatic logic [11:0] neg(input logic [15:0] d); neg = 12'd0 - d[11:0]; endfunction
	always_ff @(posedge clk) begin
		if (reset) begin
			div6 <= 0;
			w_hb <= 64; w_hd <= 320; w_hbp <= 16; w_hfp <= 46;
			w_vb <= 39; w_vd <= 224; w_vbp <= 16; w_vfp <= 24;
		end else if (we) case (addr)
			4'd0: div6  <= din[0];
			4'd1: w_hb  <= neg(din);
			4'd2: w_hd  <= neg(din);
			4'd3: w_hbp <= neg(din);
			4'd4: w_hfp <= neg(din);
			4'd5: w_vb  <= neg(din);
			4'd6: w_vd  <= neg(din);
			4'd7: w_vbp <= neg(din);
			4'd8: w_vfp <= neg(din);
			default: ;
		endcase
	end

	wire [12:0] w_ht = w_hb + w_hd, w_vt = w_vb + w_vd;
	// 6 MHz: 376-392 dots a line, 8 MHz: 500-524 (15.3-16.0 kHz); 250-275 lines
	wire ok = (div6 ? (w_ht >= 500 && w_ht <= 524 && w_hd <= 384) : (w_ht >= 376 && w_ht <= 392 && w_hd <= 336))
	       && (w_vt >= 250 && w_vt <= 275) && (w_vd >= 200 && w_vd <= 240)
	       && (w_hbp < w_hfp) && (w_hfp <= w_hb) && (w_vbp < w_vfp) && (w_vfp <= w_vb);

	logic       d6;
	logic [9:0] ht, hs0, hs1;
	logic [8:0] vt, vs0, vs1;
	logic [2:0] div;
	logic       odd;
	logic signed [10:0] hoff;
	logic [9:0] hs_a, hs_b;
	wire h_last = (hcnt == ht - 10'd1);
	wire v_last = (vcnt == vt - 9'd1);
	wire tick   = (div == (d6 ? 3'd5 : 3'd7));
	assign ce_end = tick;

	// not reset: the monitor keeps its sync while a game loads
	initial begin
		held = 0; hcnt = 0; vcnt = 0; div = 0; odd = 0; d6 = 0;
		ht = 384; hdisp = 320; hs0 = 336; hs1 = 366;
		vt = 263; vdisp = 224; vs0 = 240; vs1 = 248;
		hoff = 0; hs_a = 336; hs_b = 366;
	end
	// The added offset moves both edges of the sync by the same amount. It
	// always leaves a blank dot on either side, so the sync cannot reach the
	// picture; the line length does not change. Taken with the frame, and
	// settled long before the line's sync.
	wire signed [10:0] hoff_max = $signed({1'b0, hs0}) - $signed({1'b0, hdisp}) - 11'sd1;
	wire signed [10:0] hoff_min = $signed({1'b0, hs1}) - $signed({1'b0, ht}) + 11'sd1;
	wire signed [10:0] hoff_lim = (hoff > hoff_max) ? hoff_max : (hoff < hoff_min) ? hoff_min : hoff;
	always_ff @(posedge clk) begin
		if (tick && h_last && v_last) hoff <= 11'(hpos);
		hs_a <= 10'($signed({1'b0, hs0}) - hoff_lim);
		hs_b <= 10'($signed({1'b0, hs1}) - hoff_lim);
	end
	// Pause: the picture and its syncs run on, everything the game sees of them
	// stands still. It stops and starts again at the same point of the picture,
	// so the game goes on as if there had been no pause.
	wire vb_now = (vcnt == vdisp - 9'd1);
	wire hold   = vb_now ? pause : held;
	always_ff @(posedge clk) begin
		ce_pix <= tick; line_start <= 0; vblank_ev <= 0; field_ev <= 0; copy_ev <= 0;
		div <= tick ? 3'd0 : div + 3'd1;
		if (tick) begin
			hcnt <= h_last ? 10'd0 : hcnt + 10'd1;
			if (hcnt == hdisp - 10'd1) line_start <= 1;
			if (h_last) begin
				vcnt <= v_last ? 9'd0 : vcnt + 9'd1;
				held <= hold;
				if (vb_now && !hold) vblank_ev <= 1;
				if (!hold && vcnt == (COPY_LINES_BEFORE_END == 0 ? vdisp - 9'd1 : vt - 9'(COPY_LINES_BEFORE_END + 1))) copy_ev <= 1;
				if (v_last) begin
					if (!hold) begin odd <= ~odd; field_ev <= !odd; end
					if (ok) begin
						d6 <= div6; ht <= w_ht[9:0]; hdisp <= w_hd[9:0];
						hs0 <= 10'(w_hd + w_hbp); hs1 <= 10'(w_hd + w_hfp);
						vt <= w_vt[8:0]; vdisp <= w_vd[8:0];
						vs0 <= 9'(w_vd + w_vbp); vs1 <= 9'(w_vd + w_vfp);
					end
				end
			end
		end
		if (reset) held <= 0;
	end
	assign std    = !d6 && (hdisp == 10'd320) && (ht == 10'd384);
	assign hblank = (hcnt >= hdisp);
	assign vblank = (vcnt >= vdisp);
	assign hsync  = (hcnt >= hs_a) && (hcnt < hs_b);
	assign vsync  = (vcnt >= vs0) && (vcnt < vs1);
	assign fetch_line = v_last ? 9'd1 : (vcnt == vt - 9'd2) ? 9'd0 : vcnt + 9'd2;
	assign fetch_on   = (fetch_line < vdisp);
endmodule
