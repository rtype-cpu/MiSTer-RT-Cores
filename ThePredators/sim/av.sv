// the picture part of the core with the framework's arcade_video behind it, for tb_av.cpp
module av (input clk, input [23:0] rgb, input ce_pix, hblank, vblank, hsync, vsync, output ce, output [7:0] r, g, b, output hs, vs, de);
wire [21:0] gamma_bus;
assign gamma_bus[20:0] = 0;
wire [1:0] sl; wire ck;
arcade_video #(388, 24) arcade_video (.clk_video(clk), .ce_pix(ce_pix), .RGB_in(rgb), .HBlank(hblank), .VBlank(vblank), .HSync(hsync), .VSync(vsync),
	.CLK_VIDEO(ck), .CE_PIXEL(ce), .VGA_R(r), .VGA_G(g), .VGA_B(b), .VGA_HS(hs), .VGA_VS(vs), .VGA_DE(de), .VGA_SL(sl), .fx(3'd0), .forced_scandoubler(1'b0), .gamma_bus(gamma_bus));
endmodule
