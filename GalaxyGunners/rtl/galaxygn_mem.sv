//
// The board with its SDRAM, and the loader. ROM file: 00000 gg03 gg02 gg01, 30000 gg20,
// 40000 gg54 gg38 gg22, gg55 gg39 gg23 and so on, 64K each.
//
module galaxygn_mem (
	input             clk,
	input             reset, pause,
	input             init,         // the clock is not stable yet: the start of the memory chip waits
	input             restart,      // one clock, the ROMs begin to load: the memory chip starts again
	input       [7:0] p1, p2, dsw1, dsw2,
	input             long_frame, flip,
	input       [3:0] h_adj, v_adj,
	output            ce_pix,
	output     [14:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio,
	output            ready,

	input             ioctl_wr,
	input      [21:0] ioctl_addr,
	input       [7:0] ioctl_dout,
	output            ioctl_wait,

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

wire        rom_req, rom_ok, gfx_req, gfx_ack, gfx_ok, wr_ack;
wire [16:0] rom_addr;
wire [15:0] rom_q;
wire [17:0] gfx_addr;
wire [95:0] gfx_q;

reg         wr_req = 0, wr_bank;
reg  [21:0] wr_addr;
reg   [7:0] wr_data;
assign ioctl_wait = wr_req | ~ready;

// 27 picture ROMs: number = 3 * set + plane
wire  [4:0] num = ioctl_addr[20:16] - 5'd4;
reg   [3:0] set;
reg   [1:0] plane;
always @(*) begin
	set = 0; plane = 0;
	for (int i = 0; i < 9; i++) for (int j = 0; j < 3; j++) if (num == 5'(i * 3 + j)) begin set = 4'(i); plane = 2'(j); end
end

always @(posedge clk) begin
	if (wr_ack) wr_req <= 0;
	if (ioctl_wr && ioctl_addr[21:16] != 6'd3 && ioctl_addr[21:16] < 6'd31) begin
		wr_req  <= 1;
		wr_data <= ioctl_dout;
		wr_bank <= ioctl_addr[21:16] > 6'd3;
		// each tile row has 8 words: 4 with the first two planes, 2 with the third, 2 unused
		wr_addr <= ioctl_addr[21:16] < 6'd3 ? {4'd0, ioctl_addr[17:0]} :
		           plane[1] ? {set, ioctl_addr[15:2], 2'b10, ioctl_addr[1:0]} : {set, ioctl_addr[15:2], 1'b0, ioctl_addr[1:0], plane[0]};
	end
end

// a reset lasts at least 64 clocks, so that both processors, which have slower clocks, see it
reg [5:0] rst_cnt = 6'd63;
always @(posedge clk) if (reset | ~ready) rst_cnt <= 6'd63; else if (rst_cnt != 0) rst_cnt <= rst_cnt - 1'd1;
wire rst = reset | ~ready | rst_cnt != 0;

galaxygn game (
	.clk, .reset(rst), .pause, .p1, .p2, .dsw1, .dsw2, .long_frame, .flip, .h_adj, .v_adj,
	.snd_we(ioctl_wr && ioctl_addr[21:16] == 6'd3), .snd_wa(ioctl_addr[15:0]), .snd_wd(ioctl_dout),
	.rom_req, .rom_addr, .rom_q, .rom_ok, .gfx_req, .gfx_addr, .gfx_ack, .gfx_q, .gfx_ok,
	.ce_pix, .rgb, .hblank, .vblank, .hsync, .vsync, .audio
);

sdram sdram (
	.clk, .init, .restart, .ready, .rom_req, .rom_addr, .rom_q, .rom_ok, .gfx_req, .gfx_addr, .gfx_ack, .gfx_q, .gfx_ok,
	.wr_req, .wr_bank, .wr_addr, .wr_data, .wr_ack,
	.SDRAM_DQ, .SDRAM_A, .SDRAM_BA, .SDRAM_DQML, .SDRAM_DQMH, .SDRAM_nCS, .SDRAM_nRAS, .SDRAM_nCAS, .SDRAM_nWE, .SDRAM_CKE
);
endmodule
