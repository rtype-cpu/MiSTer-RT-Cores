// the raster alone: random H/V positions at random clocks
module vtb(input clk, input [3:0] h_adj, v_adj, input scr_sel, flip_sel, output ce_pix, hblank, vblank, hsync, vsync, output [8:0] h, count, output [3:0] sub, output [4:0] ha, va);
video v(.clk(clk), .scr_sel(scr_sel), .flip_sel(flip_sel), .h_adj(h_adj), .v_adj(v_adj), .h(h), .count(count), .sub(sub), .refresh(), .regs0(136'd0), .regs1(136'd0), .vram_a(), .vram_en(1'b1), .vram_q0(16'd0), .vram_q1(16'd0),
 .shr_a(), .shr_q(16'd0), .trom_a(), .trom_q(8'd0), .pal_a(), .pal_q0(16'd0), .pal_q1(16'd0), .gfx_req(), .gfx_a0(), .gfx_a1(), .gfx_ack(2'b11), .gfx_we(2'b0), .gfx_q(0),
 .ce_pix(ce_pix), .r(), .g(), .b(), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .late());
assign ha = v.ha; assign va = v.va;
endmodule
