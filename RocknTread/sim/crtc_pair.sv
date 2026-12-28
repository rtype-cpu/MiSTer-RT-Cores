// Two raster generators with the same register writes, the second with the added offset.
module crtc_pair (input logic clk, reset, we, input logic [3:0] addr, input logic [15:0] din, input logic signed [4:0] hpos,
	output logic hs_a, hs_b, hb, vb, diff);
	typedef struct packed {logic ce_pix, ce_end; logic [9:0] hcnt; logic [8:0] vcnt; logic hblank, vblank, vsync, line_start; logic [8:0] fetch_line; logic fetch_on; logic [9:0] hdisp; logic [8:0] vdisp; logic vblank_ev, field_ev, copy_ev;} o_t;
	o_t a, b;
	`REF u_a (.clk, .reset, .we, .addr, .din, `REFPOS .hsync(hs_a), .ce_pix(a.ce_pix), .ce_end(a.ce_end), .hcnt(a.hcnt), .vcnt(a.vcnt), .hblank(a.hblank), .vblank(a.vblank), .vsync(a.vsync), .line_start(a.line_start), .fetch_line(a.fetch_line), .fetch_on(a.fetch_on), .hdisp(a.hdisp), .vdisp(a.vdisp), .vblank_ev(a.vblank_ev), .field_ev(a.field_ev), .copy_ev(a.copy_ev));
	crtc u_b (.clk, .reset, .we, .addr, .din, .pause(1'b0), .hpos, .hsync(hs_b), .ce_pix(b.ce_pix), .ce_end(b.ce_end), .hcnt(b.hcnt), .vcnt(b.vcnt), .hblank(b.hblank), .vblank(b.vblank), .vsync(b.vsync), .line_start(b.line_start), .fetch_line(b.fetch_line), .fetch_on(b.fetch_on), .hdisp(b.hdisp), .vdisp(b.vdisp), .vblank_ev(b.vblank_ev), .field_ev(b.field_ev), .copy_ev(b.copy_ev));
	assign diff = a != b; assign hb = b.hblank; assign vb = b.vblank;
endmodule
