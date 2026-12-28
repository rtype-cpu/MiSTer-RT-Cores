// The picture: two 16x16 layers, the text layer, sprites and the mixer.
//
// Registers (word address in D80010-D80077), as the two games use them:
//   D80014-1E  x and y of background 0, background 1 and text
//   D80020     bits 1-0 turn the picture, 4 and 7 interrupt enables
//   D80068     bits 15 and 11: sprites in front of background 1
//   D8006A     palette (256 colours each) for colours 00-0F, 10-1F, 20-2F of background 0
//   D8006E     the same for background 1
//   D80072     palettes of sprites and text
//   D80076     four layers, a digit each; 3 hides it
// Layers from the back: background 0, background 1, text. Sprites are never
// in front of the text.
module video #(
	parameter int DIV = 7, HT = 448, VT = 268, LEAD = 2,
	parameter bit AS_MAME = 0          // simulation: leave out what MAME leaves out
) (
	input  logic         clk,          // 50.11 MHz
	input  logic         reset,

	input  logic [15:0]  regs [0:51],  // D80010 on
	input  logic [3:0]   hpos,
	input  logic [1:0]   gfx_bank,

	output logic [10:0]  b0_va, input logic [15:0] b0_vd,
	output logic [10:0]  b1_va, input logic [15:0] b1_vd,
	output logic [11:0]  fg_va, input logic [15:0] fg_vd,
	output logic [8:0]   sp_la, input logic [63:0] sp_ld,
	output logic [10:0]  pal_va, input logic [15:0] pal_vd,

	output logic         b0_req, b1_req, fg_req, output logic b0_bank, b1_bank,
	output logic [15:0]  b0_ra, b1_ra, output logic [13:0] fg_ra,
	input  logic         b0_ok, b1_ok, fg_ok, input logic [63:0] tile_rd,
	output logic         sp_req, output logic [17:0] sp_ra, input logic sp_ok, input logic [63:0] sp_rd,

	output logic         vblank_ev, raster_ev,
	output logic         ce_pix, hb, vb, hs, vs,
	output logic [7:0]   r, g, b,
	output logic [3:0]   late,
	output logic [15:0]  dbg_words
);
	logic       ce_end, hblank, vblank, hsync, vsync, line_start, fetch_on;
	logic [9:0] hcnt; logic [8:0] vcnt, fetch_line;
	raster #(.DIV(DIV), .HT(HT), .VT(VT), .LEAD(LEAD), .LAG(AS_MAME ? 2 : 0)) u_raster (.clk, .hpos, .ce_end, .hcnt, .vcnt, .hblank, .vblank, .hsync, .vsync,
		.line_start, .fetch_line, .fetch_on, .vblank_ev, .raster_ev);

	// turned: both counters run backwards. The games then put the text layer
	// 8 dots further on, so the chip must place it 8 dots back.
	logic flip;
	always_ff @(posedge clk) if (vblank_ev) flip <= regs[8][0] && !AS_MAME;
	wire [8:0] line = (flip ? 9'd223 - fetch_line : fetch_line) + 9'd16;
	wire [8:0] rd_x = flip ? 9'(10'd319 - hcnt) : hcnt[8:0];
	wire [8:0] fg_x = regs[6][8:0] - (flip ? 9'd8 : 9'd0);

	// what a line is drawn with stays with it until it is shown
	logic [15:0] hide0, hide1; logic front0, front1;
	always_ff @(posedge clk) begin
		if (line_start) begin
			hide0 <= AS_MAME ? 16'd0 : regs[51]; hide1 <= hide0;
			front0 <= |(regs[44] & 16'h8800); front1 <= front0;
			b0_bank <= gfx_bank[0]; b1_bank <= gfx_bank[1];
		end
	end

	logic [9:0] b0, b1, fg; logic [7:0] sp; logic [15:0] fga;
	assign fg_ra = fga[13:0];
	logic [11:0] va0, va1; assign b0_va = va0[10:0]; assign b1_va = va1[10:0];
	tile_layer #(.T16(1)) u_b0 (.clk, .reset, .line_start, .fetch_on, .line, .scrollx(regs[2][8:0]), .scrolly(regs[3][8:0]), .rd_x,
		.vaddr(va0), .vdata(b0_vd), .rom_req(b0_req), .rom_addr(b0_ra), .rom_ok(b0_ok), .rom_data(tile_rd), .pix(b0), .late(late[0]));
	tile_layer #(.T16(1)) u_b1 (.clk, .reset, .line_start, .fetch_on, .line, .scrollx(regs[4][8:0]), .scrolly(regs[5][8:0]), .rd_x,
		.vaddr(va1), .vdata(b1_vd), .rom_req(b1_req), .rom_addr(b1_ra), .rom_ok(b1_ok), .rom_data(tile_rd), .pix(b1), .late(late[1]));
	tile_layer #(.T16(0)) u_fg (.clk, .reset, .line_start, .fetch_on, .line, .scrollx(fg_x), .scrolly(regs[7][8:0]), .rd_x,
		.vaddr(fg_va), .vdata(fg_vd), .rom_req(fg_req), .rom_addr(fga), .rom_ok(fg_ok), .rom_data(tile_rd), .pix(fg), .late(late[2]));
	sprites #(.NO_FLIPX(AS_MAME)) u_sp (.clk, .reset, .copy(vblank_ev), .l_addr(sp_la), .l_data(sp_ld), .line_start, .fetch_on, .line, .ce_end, .rd_x, .rd_on(!hblank),
		.rom_req(sp_req), .rom_addr(sp_ra), .rom_ok(sp_ok), .rom_data(sp_rd), .pix(sp), .late(late[3]), .dbg_words);

	// ------------------------------------------------------------ mixer
	function automatic logic [2:0] bank4(input logic [15:0] v, input logic [1:0] n);
		case (n)
			2'd0: bank4 = v[14:12];
			2'd1: bank4 = v[10:8];
			2'd2: bank4 = v[6:4];
			2'd3: bank4 = v[2:0];
		endcase
	endfunction
	wire fg_o = |fg[3:0] && hide1[1:0] != 3;
	wire b1_o = |b1[3:0] && hide1[9:8] != 3;
	wire b0_o = hide1[13:12] != 3;
	wire sp_o = |sp[3:0] && hide1[5:4] != 3 && !fg_o && (front1 || !b1_o);
	wire [1:0] h0 = AS_MAME ? {1'b0, b0[8]} : b0[9:8], h1 = AS_MAME ? {1'b0, b1[8]} : b1[9:8];
	always_ff @(posedge clk) begin
		if (sp_o)      pal_va <= {regs[49][14:12], sp};
		else if (fg_o) pal_va <= {regs[49][6:4], fg[7:0]};
		else if (b1_o) pal_va <= {bank4(regs[47], h1), b1[7:0]};
		else if (b0_o) pal_va <= {bank4(regs[45], h0), b0[7:0]};
		else           pal_va <= 0;
	end
	function automatic logic [7:0] x5(input logic [4:0] c); x5 = {c, c[4:2]}; endfunction
	always_ff @(posedge clk) begin
		ce_pix <= ce_end;
		if (ce_end) begin
			hb <= hblank; vb <= vblank; hs <= hsync; vs <= vsync;
			{r, g, b} <= (hblank || vblank || reset) ? 24'd0 :
				{x5({pal_vd[15:12], pal_vd[3]}), x5({pal_vd[11:8], pal_vd[2]}), x5({pal_vd[7:4], pal_vd[1]})};
		end
	end
endmodule
