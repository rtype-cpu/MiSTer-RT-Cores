module tb_top
(
	input clk, reset, pause, mame_mode, flip_opt, input signed [3:0] hpos, vpos, output halt,
	input rom_we, input [14:0] rom_addr, input [7:0] rom_data,
	input [7:0] dsw, sw,
	input [1:0] tb_add, input signed [9:0] tb_dx, tb_dy,
	output ce_pix, output [7:0] rgb, output hblank, vblank, hsync, vsync, output [8:0] px, output [7:0] py,
	output [6:0] audio, output [4:0] sol,
	output [7:0] frgb, output fhb, fvb, fhs, fvs, output sel, output [8:0] line, output iow, rd21, rd22, rd23, output [7:0] ioa, iod
);
wire [1:0] sx, sy, nx, ny; wire lt;
trackball b0(.clk(clk),.reset(reset),.tick(lt&~halt),.active(~sel),.add(tb_add[0]),.dx(tb_dx),.dy(tb_dy),.sx(sx[0]),.sy(sy[0]),.nx(nx[0]),.ny(ny[0]));
trackball b1(.clk(clk),.reset(reset),.tick(lt&~halt),.active( sel),.add(tb_add[1]),.dx(tb_dx),.dy(tb_dy),.sx(sx[1]),.sy(sy[1]),.nx(nx[1]),.ny(ny[1]));
futureflash core(.clk(clk),.reset(reset),.mame_mode(mame_mode),.rom_we(rom_we),.rom_addr(rom_addr),.rom_data(rom_data),
 .dsw(dsw),.sw(sw),.tb_sx(sx),.tb_sy(sy),.tb_nx(nx),.tb_ny(ny),.tb_sel(sel),.line_tick(lt),.hpos(hpos),.vpos(vpos),.pause(pause),.halt(halt),
 .ce_pix(ce_pix),.rgb(rgb),.hblank(hblank),.vblank(vblank),.hsync(hsync),.vsync(vsync),.px(px),.py(py),.audio(audio),.sol(sol));
flipscreen fs(.clk(clk),.ce_pix(ce_pix),.flip(flip_opt),.rgb_in(rgb),.px(px),.py(py),.hb_in(hblank),.vb_in(vblank),.hs_in(hsync),.vs_in(vsync),.rgb(frgb),.hb(fhb),.vb(fvb),.hs(fhs),.vs(fvs));
assign line = core.line; assign iow = core.io_wr; assign rd21 = core.io_rd & core.io_out & core.A[1:0] == 1; assign rd22 = core.io_rd & core.io_out & core.A[1:0] == 2; assign rd23 = core.io_rd & core.io_out & core.A[1:0] == 3; assign ioa = core.A[7:0]; assign iod = core.cpu_do;
endmodule
