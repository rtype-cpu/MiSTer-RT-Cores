// the whole machine as in Arcade-FutureFlash.sv: controls, trackballs, board, Flip Screen
module pause_top(
	input clk, reset, pause, flip_opt, input signed [3:0] hpos, vpos, output halt,
	input rom_we, input [14:0] rom_addr, input [7:0] rom_data, input [7:0] dip,
	input [31:0] joy0, joy1, input [15:0] ana0, input [24:0] mouse,
	output ce_pix, output [7:0] rgb, output hb, vb, hs, vs, output [7:0] frgb, output fhb, fvb, fhs, fvs,
	output [8:0] line, output [7:0] hcc, output [6:0] audio, output [4:0] sol, output [15:0] A, output [7:0] D, output [5:0] bus, output [7:0] sw);
wire [1:0] sx, sy, nx, ny; wire lt, sel, add0, add1; wire signed [9:0] dx0, dy0, dx1, dy1; wire [8:0] px; wire [7:0] py; reg vb_d;
always @(posedge clk) vb_d <= vb;
controls c(.clk(clk),.reset(reset),.halt(halt),.frame(vb & ~vb_d),.joy0(joy0),.joy1(joy1),.ana0(ana0),.ana1(16'd0),.mouse(mouse),.stick_speed(2'd0),.ball_speed(2'd0),
 .cocktail(dip[0]),.test(1'b0),.add0(add0),.add1(add1),.dx0(dx0),.dy0(dy0),.dx1(dx1),.dy1(dy1),.sw(sw));
trackball b0(.clk(clk),.reset(reset),.tick(lt&~halt),.active(~sel),.add(add0),.dx(dx0),.dy(dy0),.sx(sx[0]),.sy(sy[0]),.nx(nx[0]),.ny(ny[0]));
trackball b1(.clk(clk),.reset(reset),.tick(lt&~halt),.active( sel),.add(add1),.dx(dx1),.dy(dy1),.sx(sx[1]),.sy(sy[1]),.nx(nx[1]),.ny(ny[1]));
futureflash core(.clk(clk),.reset(reset),.pause(pause),.halt(halt),.mame_mode(1'b0),.rom_we(rom_we),.rom_addr(rom_addr),.rom_data(rom_data),
 .dsw(dip),.sw(sw),.tb_sx(sx),.tb_sy(sy),.tb_nx(nx),.tb_ny(ny),.tb_sel(sel),.line_tick(lt),.hpos(hpos),.vpos(vpos),
 .ce_pix(ce_pix),.rgb(rgb),.hblank(hb),.vblank(vb),.hsync(hs),.vsync(vs),.px(px),.py(py),.audio(audio),.sol(sol));
flipscreen fs(.clk(clk),.ce_pix(ce_pix),.flip(flip_opt),.rgb_in(rgb),.px(px),.py(py),.hb_in(hb),.vb_in(vb),.hs_in(hs),.vs_in(vs),.rgb(frgb),.hb(fhb),.vb(fvb),.hs(fhs),.vs(fvs));
assign line = core.line; assign hcc = core.hcc; assign A = core.A; assign D = core.cpu_do;
assign bus = {core.mreq_n, core.iorq_n, core.rd_n, core.wr_n, core.int_n, core.nmi_n};
endmodule
