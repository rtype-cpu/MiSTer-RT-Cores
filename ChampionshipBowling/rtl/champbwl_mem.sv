//
// The board with its ROMs: loading, SDRAM.
// Order of the file: program 64 KB, colour PROMs 1 KB, 1 KB empty, battery RAM contents 2 KB,
// then from 11000: pictures 4 x 128 KB, sound samples 1 MB.
//
module champbwl_mem
(
	input             clk,
	input             locked,       // the PLL runs steadily
	input             reset,
	input             pause,
	output            paused,
	input             as_mame,

	input             ioctl_wr,     // ROM file
	input      [24:0] ioctl_addr,
	input       [7:0] ioctl_dout,
	output            ioctl_wait,
	input             nv_wr,        // saved battery RAM
	output      [7:0] nv_q,
	output            nv_changed,

	input       [5:0] in1, in2,
	input       [7:0] dsw,
	input       [3:0] x1, y1, x2, y2,
	output            ball_sel, ball_clr,
	output      [7:0] misc,

	input signed [3:0] h_adj, v_adj,
	input       [1:0] shorter,
	output            ce_pix,
	output     [14:0] rgb,
	output            hblank, vblank, hsync, vsync, frame, line_start, over,
	output signed [15:0] left, right,
	output            snd_tick,

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

wire        ready;
wire [24:0] big = ioctl_addr - 25'h11000;
wire        low_part = ioctl_addr < 25'h11000;
reg         wr_req = 0, wr_pcm;
reg  [19:0] wr_addr;
reg   [7:0] wr_data;
wire        wr_ack;
assign ioctl_wait = wr_req | ~ready;

// The 8 bytes of a tile row lie together: tile and row, half, plane.
always @(posedge clk) begin
	if (wr_ack) wr_req <= 0;
	if (ioctl_wr & ~low_part & big < 25'h180000) begin
		wr_req <= 1; wr_data <= ioctl_dout;
		wr_pcm <= big[20:19] != 0;
		wr_addr <= big[20:19] != 0 ? {~big[19], big[18:0]} : {1'b0, big[16:5], big[4], big[2:0], big[3], big[18:17]};
	end
end

wire        gfx_req, gfx_ack, gfx_ok, pcm_req, pcm_ok;
wire [15:0] gfx_addr;
wire [63:0] gfx_q;
wire [19:0] pcm_addr;
wire  [7:0] pcm_q;
// The chip is started again only after 341 us of steady PLL lock: commands on an unsteady clock are lost, and the chip
// would keep the mode the core before this one had set. sdram.sv then waits another 250 us.
reg   [2:0] lock = 0;
reg  [13:0] boot = 0;
always @(posedge clk) begin
	lock <= {lock[1:0], locked};
	if (~lock[2]) boot <= 0; else if (~&boot) boot <= boot + 1'd1;
end

sdram sdram
(
	.clk(clk), .init(~&boot), .ready(ready),
	.pcm_req(pcm_req), .pcm_addr(pcm_addr), .pcm_q(pcm_q), .pcm_ok(pcm_ok),
	.gfx_req(gfx_req), .gfx_addr(gfx_addr), .gfx_ack(gfx_ack), .gfx_q(gfx_q), .gfx_ok(gfx_ok),
	.wr_req(wr_req), .wr_pcm(wr_pcm), .wr_addr(wr_addr), .wr_data(wr_data), .wr_ack(wr_ack),
	.*
);

wire nv_default = ioctl_wr & ioctl_addr[24:11] == 25'h10800 >> 11;
champbwl board
(
	.clk(clk), .reset(reset), .pause(pause), .paused(paused), .as_mame(as_mame),
	.rom_we(ioctl_wr & ioctl_addr < 25'h10000), .prom_we(ioctl_wr & ioctl_addr[24:10] == 15'h40),
	.rom_addr(ioctl_addr[15:0]), .rom_data(ioctl_dout),
	.nv_addr(ioctl_addr[10:0]), .nv_din(ioctl_dout), .nv_we(nv_default | nv_wr), .nv_q(nv_q), .nv_changed(nv_changed),
	.in1(in1), .in2(in2), .dsw(dsw), .x1(x1), .y1(y1), .x2(x2), .y2(y2), .ball_sel(ball_sel), .ball_clr(ball_clr), .misc(misc),
	.h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.frame(frame), .line_start(line_start), .over(over),
	.gfx_req(gfx_req), .gfx_addr(gfx_addr), .gfx_ack(gfx_ack), .gfx_q(gfx_q), .gfx_ok(gfx_ok),
	.pcm_req(pcm_req), .pcm_addr(pcm_addr), .pcm_q(pcm_q), .pcm_ok(pcm_ok),
	.left(left), .right(right), .snd_tick(snd_tick)
);

endmodule
