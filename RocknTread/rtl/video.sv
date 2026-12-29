// The picture: text, background and rotation layers, sprites, and the mixer
// that looks up the priority memory for every dot.
//
// The mixer follows the MegaSystem 32 one (Arcade-JalecoMS32_MiSTer by Paul
// Priest, GPL-3.0-or-later, after MAME): this board has the same priority
// memory layout. The index is
//   12 no sprite  11 no text  10 always 1  9 no rotation layer  8 always 1
//   7 no background  6-3 sprite priority  2-0 zero
// and the byte there gives the layer in bits 5-3 (0 sprite, 1 background,
// 2 rotation, 6 text) and bit 6 for the backdrop.
module video (
	input  logic         clk,
	input  logic         reset,

	input  logic         crtc_we, scr_we, rot_we,   // register writes
	input  logic [5:1]   reg_a,
	input  logic [15:0]  reg_d,
	input  logic         flip_osd,       // turns the finished picture 180 degrees
	input  logic [3:0]   layer_off,      // sprites, text, background, rotation
	input  logic         pause,
	input  logic signed [4:0] hpos,      // moves the horizontal sync only, see crtc.sv
	input  logic [1:0]   shorter,        // the finished picture in less of the line, see short_line.sv

	output logic [12:0]  fg_va, input logic [15:0] fg_vd,
	output logic [12:0]  bg_va, input logic [15:0] bg_vd,
	output logic [14:0]  rot_va, input logic [15:0] rot_vd,
	output logic [12:0]  obj_va, input logic [15:0] obj_vd,
	output logic [12:0]  pri_va, input logic [7:0] pri_vd,
	output logic [14:0]  pal_va, input logic [15:0] pal_vd,

	output logic         fg_req, output logic [16:0] fg_ra, input logic fg_ok,
	output logic         bg_req, output logic [17:0] bg_ra, input logic bg_ok,
	output logic         ro_req, output logic [17:0] ro_ra, input logic ro_ok,
	input  logic [63:0]  tile_rd,
	output logic         sp_req, output logic [18:0] sp_ra, input logic sp_ok,
	input  logic [63:0]  sp_rd,

	output logic         vblank_ev, field_ev, held,

	output logic         ce_pix, hb, vb, hs, vs,
	output logic [7:0]   r, g, b,
	output logic [3:0]   late,
	output logic [15:0]  dbg_words
);
	logic        ce_end, hblank, vblank, hsync, vsync, line_start, fetch_on, copy_ev, std;
	logic [9:0]  hcnt, hdisp; logic [8:0] vcnt, fetch_line, vdisp;
	crtc crtc (.clk, .reset, .we(crtc_we && reg_a[5] == 0), .addr(reg_a[4:1]), .din(reg_d), .pause, .hpos,
		.ce_pix(), .ce_end, .hcnt, .vcnt, .hblank, .vblank, .hsync, .vsync, .line_start,
		.fetch_line, .fetch_on, .hdisp, .vdisp, .vblank_ev, .field_ev, .copy_ev, .held, .std);

	logic [15:0] fs [0:7], bs [0:7], rs [0:23];
	always_ff @(posedge clk) begin
		if (reset) begin
			for (int i = 0; i < 8; i++) begin fs[i] <= 0; bs[i] <= 0; end
			for (int i = 0; i < 24; i++) rs[i] <= 0;
		end else begin
			if (scr_we && !reg_a[5] && !reg_a[4]) fs[reg_a[3:1]] <= reg_d;
			if (scr_we && !reg_a[5] &&  reg_a[4]) bs[reg_a[3:1]] <= reg_d;
			if (rot_we && reg_a < 24) rs[reg_a] <= reg_d;
		end
	end

	wire [8:0] line = flip_osd ? vdisp - 9'd1 - fetch_line : fetch_line;
	wire [8:0] rd_x = flip_osd ? 9'(hdisp - 10'd1 - hcnt) : hcnt[8:0];

	logic [11:0] fg, bg, ro; logic [15:0] sp;
	tile_layer #(.T16(0), .CW(6), .RW(6), .GA(17)) u_fg (.clk, .reset, .line_start, .fetch_on, .line, .hdisp, .rd_x,
		.scrollx(fs[2]), .scrolly(fs[5]), .vaddr(fg_va), .vdata(fg_vd),
		.rom_req(fg_req), .rom_addr(fg_ra), .rom_ok(fg_ok), .rom_data(tile_rd), .pix(fg), .late(late[2]));
	tile_layer #(.T16(1), .CW(8), .RW(4), .GA(18)) u_bg (.clk, .reset, .line_start, .fetch_on, .line, .hdisp, .rd_x,
		.scrollx(bs[0] + bs[2] + 16'h14), .scrolly(bs[3] + bs[5]), .vaddr(bg_va), .vdata(bg_vd),
		.rom_req(bg_req), .rom_addr(bg_ra), .rom_ok(bg_ok), .rom_data(tile_rd), .pix(bg), .late(late[1]));
	tile_layer #(.T16(1), .CW(7), .RW(7), .GA(18)) u_rot (.clk, .reset, .line_start, .fetch_on, .line, .hdisp, .rd_x,
		.scrollx(rs[0] - 16'h400), .scrolly(rs[2] - 16'h400), .vaddr(rot_va), .vdata(rot_vd),
		.rom_req(ro_req), .rom_addr(ro_ra), .rom_ok(ro_ok), .rom_data(tile_rd), .pix(ro), .late(late[0]));
	sprite_line u_spr (.clk, .reset, .copy(copy_ev), .o_addr(obj_va), .o_data(obj_vd), .line_start, .fetch_on, .line,
		.hdisp, .ce_end, .rd_x, .rd_on(!hblank), .rom_req(sp_req), .rom_addr(sp_ra), .rom_ok(sp_ok), .rom_data(sp_rd),
		.pix(sp), .late(late[3]), .dbg_words);

	// ------------------------------------------------------------ mixer
	// dot -> line buffers (1) -> index (2) -> priority (3) -> palette
	// address (4) -> palette (5); taken on the dot's last clock.
	wire sp_o = |sp[7:0] && !layer_off[3], fg_o = |fg[7:0] && !layer_off[2];
	wire bg_o = |bg[7:0] && !layer_off[1], ro_o = |ro[7:0] && !layer_off[0];
	logic [15:0] sp1; logic [11:0] fg1, bg1, ro1; logic [3:0] o1;
	always_ff @(posedge clk) begin
		pri_va <= {~sp_o, ~fg_o, 1'b1, ~ro_o, 1'b1, ~bg_o, sp_o ? sp[15:12] : 4'd0, 3'd0};
		sp1 <= sp; fg1 <= fg; bg1 <= bg; ro1 <= ro; o1 <= {sp_o, fg_o, bg_o, ro_o};
		if (pri_vd[6]) pal_va <= 0;
		else case (pri_vd[5:3])
			3'd0: pal_va <= o1[3] ? {3'b000, sp1[11:0]} : 15'd0;
			3'd1: pal_va <= o1[1] ? {3'b001, bg1} : 15'd0;
			3'd2: pal_va <= o1[0] ? {3'b010, ro1} : 15'd0;
			3'd6: pal_va <= o1[2] ? {3'b110, fg1} : 15'd0;
			default: pal_va <= 0;
		endcase
	end
	logic ce1, hb1, vb1, hs1, vs1; logic [14:0] c1, c;
	always_ff @(posedge clk) begin
		ce1 <= ce_end;
		if (ce_end) begin
			hb1 <= hblank; vb1 <= vblank; hs1 <= hsync; vs1 <= vsync;
			c1 <= (hblank || vblank || reset) ? 15'd0 : {pal_vd[5:1], pal_vd[10:6], pal_vd[15:11]};
		end
	end
	short_line u_short (.clk, .want(shorter), .std, .ce_in(ce1), .hb_in(hb1), .vb_in(vb1), .hs_in(hs1), .vs_in(vs1), .c_in(c1),
		.ce(ce_pix), .hb, .vb, .hs, .vs, .c);
	function automatic logic [7:0] x5(input logic [4:0] v); x5 = {v, v[4:2]}; endfunction
	assign r = x5(c[14:10]), g = x5(c[9:5]), b = x5(c[4:0]);
endmodule
