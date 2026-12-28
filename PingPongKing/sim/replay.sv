// Picture part of the board alone, for the pictures of MAME's memory. The lines between are those of ppking_board.sv.
module top #(parameter AS_MAME = 0)
(
	input clk, flip, spr_buf, rom_wr, input [17:0] rom_addr, input [7:0] rom_data, output s_frame, ce_pix, output reg hblank, vblank, output reg [23:0] rgb
);
reg [2:0] div = 0; always @(posedge clk) div <= div + 1'd1;
assign ce_pix = &div;
wire [8:0] h; wire [7:0] v; wire hb, vb, line_end;
video_timing timing (.clk(clk), .ce_pix(ce_pix), .h_adj(4'd0), .v_adj(4'd0), .h(h), .v(v), .line_end(line_end), .irq_main(s_frame), .irq_sub(), .hblank(hb), .vblank(vb), .hsync(), .vsync());
wire [14:0] c; wire [8:0] x = h - 9'd92;
video #(AS_MAME) video (.clk(clk), .ce_pix(ce_pix), .line_end(line_end), .act(~hb), .x(x[7:0]), .y(v), .flip(flip), .spr_buf(spr_buf), .a(12'd0), .din(8'd0),
	.spr_we(3'd0), .scr_we(1'b0), .fgs_we(1'b0), .att_we(1'b0), .pal_we(2'd0), .vid_we(1'b0), .col_we(1'b0), .txt_we(1'b0),
	.spr_q0(), .spr_q1(), .spr_q2(), .pal_q0(), .pal_q1(), .vid_q(), .col_q(), .txt_q(), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .rgb(c));
reg [2:0] hb_d, vb_d;
always @(posedge clk) if (ce_pix) begin
	hb_d <= {hb_d[1:0], hb}; vb_d <= {vb_d[1:0], vb}; {hblank, vblank} <= {hb_d[2], vb_d[2]};
	rgb <= {c[14:10], c[14:12], c[9:5], c[9:7], c[4:0], c[4:2]};
end
endmodule
