// rtl/video.sv, then the sync part of MiSTer's sys/: the VSync of arcade_video (taken at each HSync) and the composite sync generator.
module hstep_top (input logic clk, reset, we, input logic [4:0] addr, input logic [15:0] din, input logic flip_osd, pause, input logic signed [4:0] hpos,
	output logic hs, vs, cs, de, held);
	logic ce_pix, hb, vb, h, v;
	video u (.clk, .reset, .crtc_we(we), .scr_we(1'b0), .rot_we(1'b0), .reg_a(addr), .reg_d(din), .flip_osd, .layer_off(4'd0), .pause, .hpos, .held,
		.fg_vd(16'd0), .bg_vd(16'd0), .rot_vd(16'd0), .obj_vd(16'd0), .pri_vd(8'd0), .pal_vd(16'd0),
		.fg_ok(1'b1), .bg_ok(1'b1), .ro_ok(1'b1), .sp_ok(1'b1), .tile_rd(64'd0), .sp_rd(64'd0), .ce_pix, .hb, .vb, .hs(h), .vs(v));
	always_ff @(posedge clk) if (ce_pix) begin hs <= h; if (!hs && h) vs <= v; de <= !(hb || vb); end
	csync c (.clk, .hsync(hs), .vsync(vs), .csync(cs));
endmodule
