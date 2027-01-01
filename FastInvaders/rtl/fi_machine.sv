// Fast Invaders (Fiberglass, 1979): the whole board, drawn after its schematics.
//   sheets "1187 1" and "1187 2": processor board and picture board of the 6845 version
//   sheets "1186 1" and "1186 2": the 8275 version, with the game board (shots, cannon, shields, collisions)
// Everything runs on one enable: ce = one picture dot (11.5 MHz on the board).
// The DMA controller stops the processor, from the schematics; this differs from MAME, where
// DMA takes no time.
//
// Cannon, shots, shields and collisions are built from the schematics of the game board; MAME
// does not model them.
module fi_machine
(
	input  logic        clk,
	input  logic        ce,
	input  logic        rst,
	input  logic        v8275,          // 1 = 8275 version

	input  logic        dl_wr,          // 0000-27FF program, 2800-33FF characters, 3400-34FF PROM
	input  logic [15:0] dl_addr,
	input  logic  [7:0] dl_data,

	input  logic        coin, start1, start2, fire, tilt, left, right,   // 1 = pressed
	input  logic  [7:2] dip,
	input  logic  [1:0] shot_speed,

	output logic  [9:0] h,              // place of the dot that px belongs to
	output logic  [8:0] v,
	output logic        px,
	output logic        de,
	output logic        frame_end,      // 1 with the last dot of a frame

	output logic  [4:0] snd,            // fire, explosion, spaceship, march, invader hit
	output logic        coin_ff,        // the board cannot take a coin now
	output logic        coin_counter
);

// ---------------------------------------------------------------- raster
// 6845 version: 46 characters of 16 dots, 21 rows of 14 lines + 18 lines = 312 (as its program sets the 6845)
// 8275 version: 48 characters, 21 rows of 14 lines = 294 (as its program sets the 8275)
wire [9:0] hlast = v8275 ? 10'd767 : 10'd735;
wire [8:0] vlast = v8275 ? 9'd293  : 9'd311;
wire [9:0] hs_end = v8275 ? 10'd767 : 10'd719;       // last dot of the horizontal retrace, which starts at dot 640
logic [3:0] ra;                                       // line in the character row
logic [4:0] row;
logic [9:0] base;                                     // first character of the row
wire  line_end = h == hlast;
assign frame_end = line_end && v == vlast;
assign de = h < 640 && v < 266;

wire  row_end = ra == 13;
always_ff @(posedge clk) begin
	if (ce) begin
		h <= line_end ? 10'd0 : h + 10'd1;
		if (line_end) begin
			v <= frame_end ? 9'd0 : v + 9'd1;
			ra <= (frame_end || row_end) ? 4'd0 : ra + 4'd1;
			if (frame_end) begin row <= 0; base <= 0; end
			else if (row_end) begin row <= row + 5'd1; base <= base + 10'd40; end
		end
	end
	if (rst) begin h <= 0; v <= 0; ra <= 0; row <= 0; base <= 0; end
end

// ---------------------------------------------------------------- processor, 6.1441 MHz crystal / 2
logic [17:0] acc;
logic        cpu_en;
wire  [18:0] acc_n = {1'b0,acc} + 19'd61441;
wire         tick = acc_n >= 19'd230000;              // 11.5 MHz * 61441 / 230000 = 3.07205 MHz
wire         ce_cpu = ce & tick;
always_ff @(posedge clk) begin
	if (ce) acc <= tick ? 18'(acc_n - 19'd230000) : acc_n[17:0];
	if (rst) acc <= 0;
end

logic [15:0] cpu_a, dma_a;
logic  [7:0] cpu_do, cpu_di, mem_q, pic_q, dma_q, pic_v;
logic        mrd, iord, inta, mwr, iowr, iordstb, intastb, hrq, hlda, intr;
logic        trap_l, rst75_l, rst65_l, rst55_l, sid_l;
i8085 cpu(
	.clk, .ce(ce_cpu), .rst, .addr(cpu_a), .dout(cpu_do), .din(cpu_di), .mrd, .iord, .inta,
	.mwr_stb(mwr), .iowr_stb(iowr), .iord_stb(iordstb), .inta_stb(intastb), .hold(hrq), .hlda,
	.trap(trap_l), .rst75(rst75_l), .rst65(rst65_l), .rst55(rst55_l), .intr, .sid(sid_l), .sod(),
	.dbg_op(), .dbg_int(), .dbg_kind());

wire [3:0] port = cpu_a[7:4];
wire [15:0] ds_wr = iowr ? 16'd1 << port : 16'd0;
wire [15:0] ds_rd = iordstb ? 16'd1 << port : 16'd0;

// ---------------------------------------------------------------- memory: 10K program, 6K RAM (2800-3FFF), A15 is not decoded
wire [15:0] bus_a = hlda ? dma_a : cpu_a;
wire  [7:0] rom_q, ram_q;
fi_ram #(14) rom(.clk, .we(dl_wr && dl_addr < 16'h2800), .wa(dl_addr[13:0]), .wd(dl_data), .ra(bus_a[13:0]), .rd(rom_q));
wire is_rom = !bus_a[14] && bus_a[13:0] <  14'h2800;
wire is_ram = !bus_a[14] && bus_a[13:0] >= 14'h2800;
fi_ram #(13) ram(.clk, .we(mwr && !cpu_a[14] && cpu_a[13:0] >= 14'h2800), .wa({cpu_a[12:0]}), .wd(cpu_do), .ra(bus_a[12:0]), .rd(ram_q));
assign mem_q = is_rom ? rom_q : is_ram ? ram_q : 8'hFF;

logic [7:0] io_q, crtc_q;
always_comb begin
	case (port)
		1: io_q = dma_q;
		2: io_q = crtc_q;
		3: io_q = pic_q;
		6: io_q = {dip, ~right, ~left};
		default: io_q = 8'hFF;
	endcase
	cpu_di = inta ? pic_v : iord ? io_q : mem_q;
end

// ---------------------------------------------------------------- ports 40, 50, 70, 80
logic [7:0] pos_gun, pos_shot, ctl;
always_ff @(posedge clk) begin
	if (ds_wr[4]) pos_gun  <= cpu_do;
	if (ds_wr[5]) pos_shot <= cpu_do;
	if (ds_wr[7]) ctl      <= cpu_do;
	if (ds_wr[8]) snd      <= cpu_do[4:0];
	if (rst) begin pos_gun <= 0; pos_shot <= 0; ctl <= 0; snd <= 0; end
end
assign coin_counter = ctl[3];
assign coin_ff = rst65_l | ctl[1];    // the program holds it clear for 60 ms after each coin

// ---------------------------------------------------------------- buttons: each press sets a flip-flop, the program clears it
logic [4:0] btn, btn_old;
logic       irq0;
always_ff @(posedge clk) begin
	if (ce) begin
		btn <= {tilt, fire, start2, start1, coin}; btn_old <= btn;
		if (btn[0] && !btn_old[0]) rst65_l <= 1;
		if ((btn[1] && !btn_old[1]) || (btn[2] && !btn_old[2])) rst55_l <= 1;
		if (btn[2] && !btn_old[2]) sid_l <= 1; else if (btn[1] && !btn_old[1]) sid_l <= 0;   // tells which start button
		if (btn[3] && !btn_old[3]) irq0   <= 1;
		if (btn[4] && !btn_old[4]) trap_l <= 1;
	end
	if (ctl[0] || rst) rst55_l <= 0;
	if (ctl[1] || rst) rst65_l <= 0;
	if (ctl[2] || rst) trap_l  <= 0;
	if (ctl[4] || rst) irq0    <= 0;
	if (rst) begin sid_l <= 0; btn <= '1; btn_old <= '1; end
end

// ---------------------------------------------------------------- position counters and their PROM
// AR counts pairs of dots from dot 64 on, AV counts lines from line 8 on. Both stop at 255.
wire  [7:0] ar = h < 64 ? 8'd0 : h < 576 ? 8'((h - 10'd64) >> 1) : h < 640 ? 8'd255 : 8'd0;
logic [7:0] av;
wire        vrtc = v8275 ? v >= 266 : (v >= 266 && v < 282);
always_ff @(posedge clk) begin
	if (ce && h == hs_end) begin
		if (vrtc) av <= 0;
		else if (v >= 8 && v < 266 && av != 255) av <= av + 8'd1;
	end
	if (rst) av <= 0;
end

// The dump reads all ones at every odd address, which no working board can have: A0 is held low here.
logic [3:0] prom[256];
logic [3:0] pq;
always_ff @(posedge clk) begin
	if (dl_wr && dl_addr[15:8] == 8'h34) prom[dl_addr[7:0]] <= dl_data[3:0];
	pq <= prom[{ar[7:1], 1'b0}];
end
wire line_top = pq[0], win_shield = pq[1], win_gun = pq[2], line_bottom = pq[3];

// ---------------------------------------------------------------- one-shots (9602), in dots
localparam T_GUN   = 11884;   // 100 K, 33 nF (hard to read; with more the cannon falls apart at the far right of the 8275 version)
localparam T_SHOTV = 1711;    // 47 K, 10 nF
localparam T_SHOTH = 132;     // 2.7 K, 10 nF
localparam T_CUT   = 25;      // 2.2 K, 2.2 nF
logic [14:0] c_gun;  logic [10:0] c_sv;  logic [7:0] c_sh;  logic [4:0] c_cut;
logic        m_gun, m_sv, m_sh, m_top;
wire         eq_gun = av == pos_gun, eq_sv = av == pos_shot, eq_sh = ar == shot_h;
wire         q_gun = c_gun != 0, q_sv = c_sv != 0, q_sh = c_sh != 0;

logic  [7:0] shot_h;          // counter behind the 555
logic [23:0] f555;
logic  [2:0] clr555;
logic        irq0_old;
logic [23:0] inc555;
always_comb case (shot_speed)
	0: inc555 = 24'd438;      // 300 Hz (16777216 * f / 11.5 MHz)
	1: inc555 = 24'd292;      // 200 Hz
	2: inc555 = 24'd584;      // 400 Hz
	3: inc555 = 24'd875;      // 600 Hz
endcase
wire [24:0] f555_n = {1'b0,f555} + {1'b0,inc555};

logic        shot_on;
logic [15:0] crt_sh;
logic        run75;
logic  [7:0] shield_sh, gun_sh;
wire crt    = crt_sh[15] & de & (run75 | ~v8275);
wire shield = shield_sh[7];
wire gun    = gun_sh[7] & win_gun;
wire shot   = q_sh & q_sv & shot_on;
wire top_hit = shot & line_top;
assign px = (crt | shield | gun | shot) & de;

always_ff @(posedge clk) begin
	if (ce) begin
		m_gun <= eq_gun; m_sv <= eq_sv; m_sh <= eq_sh; m_top <= line_top;
		if (c_gun != 0) c_gun <= c_gun - 15'd1; else if (eq_gun && !m_gun) c_gun <= 15'(T_GUN);
		if (c_sv  != 0) c_sv  <= c_sv  - 11'd1; else if (eq_sv  && !m_sv ) c_sv  <= 11'(T_SHOTV);
		if (c_cut != 0) c_cut <= c_cut - 5'd1;  else if (line_top && !m_top) c_cut <= 5'(T_CUT);
		if (c_sh  != 0) c_sh  <= c_sh  - 8'd1;  else if (eq_sh  && !m_sh ) c_sh  <= 8'(T_SHOTH);
		if (c_cut != 0 || (line_top && !m_top)) c_sh <= 0;

		irq0_old <= irq0;
		f555 <= f555_n[23:0];
		if (f555_n[24]) shot_h <= shot_h + 8'd1;
		if (irq0 && !irq0_old) clr555 <= 6; else if (clr555 != 0) clr555 <= clr555 - 3'd1;
		if (clr555 != 0) shot_h <= 0;

		if (ctl[6]) shot_on <= 1; else if (ctl[7] || top_hit) shot_on <= 0;
	end
	if (rst) begin
		{m_gun, m_sv, m_sh, m_top} <= '1; c_gun <= 0; c_sv <= 0; c_cut <= 0; c_sh <= 0;
		irq0_old <= 0; f555 <= 0; shot_h <= 0; clr555 <= 0; shot_on <= 0;
	end
end

// ---------------------------------------------------------------- DMA
logic [3:0] drq, dack;
logic       xfer, tc, drq0, drq1, drq2;
assign drq = {1'b0, drq2, drq1, drq0};
i8257 dma(.clk, .ce(ce_cpu), .rst, .a(cpu_a[3:0]), .din(cpu_do), .wr_stb(ds_wr[1]), .rd_stb(ds_rd[1]), .dout(dma_q),
	.drq, .hrq, .hlda, .addr(dma_a), .dack, .xfer, .tc);

// channel 0: characters.  Channel 1: one byte of the shields for each line.  Channel 2: one byte of the cannon for each line
logic [9:0] vcnt, want;
logic       on75, ien75, irq75, tc_latch;
// 8275: after a start command the picture comes back with the next frame, a stop command blanks it at once
logic       m_top2, m_hg;
wire        h_gun = q_gun & (h >= 640 && h <= hs_end);
always_ff @(posedge clk) begin
	if (ce) begin
		if (h == 0 && v == 266) begin vcnt <= 0; want <= 0; if (!v8275) drq0 <= 1; end
		// 8275: during each row the characters of the next one are fetched
		if (h == 0 && v == 280) run75 <= on75; else if (!on75) run75 <= 0;
		if (v8275 && h == 0 && ra == 0 && v < 266 && vcnt < want) begin run75 <= 0; want <= vcnt; end   // a row came too late: dark until the next frame
		else if (v8275 && on75 && (run75 || v == 280) && h == 0 && ra == 0 && (v < 252 || v == 280)) want <= want + 10'd40;
		if (h == 0 && v == 252 && ien75 && v8275) irq75 <= 1;
		m_top2 <= line_top; if (line_top && !m_top2) drq1 <= 1;
		m_hg <= h_gun;      if (h_gun && !m_hg)      drq2 <= 1;
	end
	if (xfer) begin
		if (dack[0]) begin vcnt <= vcnt + 10'd1; if (tc) begin if (!v8275) drq0 <= 0; tc_latch <= 1; end end
		if (dack[1]) drq1 <= 0;
		if (dack[2]) drq2 <= 0;
	end
	if (v8275) drq0 <= vcnt + (xfer && dack[0] ? 10'd1 : 10'd0) < want;
	if (ds_wr[2] || ds_rd[2]) tc_latch <= 0;
	if (ds_rd[2] && cpu_a[0]) irq75 <= 0;
	if (rst) begin run75 <= 0; vcnt <= 0; want <= 0; drq0 <= 0; drq1 <= 0; drq2 <= 0; irq75 <= 0; tc_latch <= 0; m_top2 <= 1; m_hg <= 0; end
end
assign rst75_l = v8275 ? irq75 : tc_latch;

always_ff @(posedge clk) begin
	if (xfer && dack[1]) shield_sh <= mem_q;
	else if (ce && win_shield && h[1:0] == 1) shield_sh <= {shield_sh[6:0], 1'b0};
	if (xfer && dack[2]) gun_sh <= mem_q;
	else if (ce && win_gun && q_gun && !h[0]) gun_sh <= {gun_sh[6:0], 1'b0};
	if (rst) begin shield_sh <= 0; gun_sh <= 0; end
end

// ---------------------------------------------------------------- characters: the picture board has its own copy of the codes
logic [7:0] code, fl, fr;
logic [9:0] next_a;
logic [3:0] next_ra;
wire        next_row = line_end_c && row_end;
wire        line_end_c = h[9:4] == hlast[9:4];
always_ff @(posedge clk) begin
	if (line_end_c) begin
		next_a  <= v == vlast ? 10'd0 : row_end ? base + 10'd40 : base;
		next_ra <= (v == vlast || row_end) ? 4'd0 : ra + 4'd1;
	end
	else begin next_a <= base + {4'd0, h[9:4]} + 10'd1; next_ra <= ra; end
end
fi_ram #(10) cram(.clk, .we(xfer && dack[0]), .wa(vcnt), .wd(mem_q), .ra(next_a), .rd(code));
wire dl_f = dl_wr && dl_addr >= 16'h2800 && dl_addr < 16'h3400;
wire [11:0] dl_fa = dl_addr[11:0] - 12'h800;          // 000-5FF left halves, 600-BFF right halves
fi_ram #(11) fontl(.clk, .we(dl_f && dl_fa <  12'h600), .wa(dl_fa[10:0]), .wd(dl_data), .ra({code[6:0], next_ra}), .rd(fl));
fi_ram #(11) fontr(.clk, .we(dl_f && dl_fa >= 12'h600), .wa(11'(dl_fa - 12'h600)), .wd(dl_data), .ra({code[6:0], next_ra}), .rd(fr));
always_ff @(posedge clk) if (ce) crt_sh <= h[3:0] == 15 ? (code[6:5] == 3 ? 16'd0 : {fl, fr}) : {crt_sh[14:0], 1'b0};

// ---------------------------------------------------------------- collisions
logic [6:1] hit;
always_ff @(posedge clk) begin
	if (ce) begin
		if (crt & shield)      hit[1] <= 1;
		if (shield & shot & de) hit[2] <= 1;
		if (crt & gun)         hit[3] <= 1;
		if (crt & line_bottom) hit[4] <= 1;
		if (crt & shot)        hit[5] <= 1;       // also the light pen input of the 6845 / 8275
		if (top_hit)           hit[6] <= 1;
	end
	if (ds_wr[10]) hit[1] <= 0;
	if (ds_wr[11]) hit[2] <= 0;
	if (ds_wr[12]) hit[3] <= 0;
	if (ds_wr[13]) hit[4] <= 0;
	if (ds_wr[14]) hit[5] <= 0;
	if (ds_wr[15]) hit[6] <= 0;
	if (rst) hit <= 0;
end
i8259 pic(.clk, .rst, .a0(cpu_a[0]), .din(cpu_do), .wr_stb(ds_wr[3]), .dout(pic_q),
	.ir({1'b0, hit, irq0}), .intr, .inta_stb(intastb), .inta_data(pic_v));

// ---------------------------------------------------------------- 6845 / 8275 as the program sees them
// The picture timing is fixed above. What the program writes into the timing registers has no effect here.
logic [9:0] lp;                 // 6845: character address, two characters after the place of the hit
logic [6:0] lp_col; logic [5:0] lp_row;
logic [4:0] areg;
logic       hit5_old, par;
always_ff @(posedge clk) begin
	hit5_old <= hit[5];
	if (hit[5] && !hit5_old) begin lp <= base + {4'd0, h[9:4]} + 10'd2; lp_col <= {1'b0,h[9:4]} + 7'd3; lp_row <= {1'b0,row}; end
	if (ds_wr[2]) begin
		if (!cpu_a[0]) areg <= cpu_do[4:0];
		else begin
			par <= 0;
			case (cpu_do[7:5])
				0: begin on75 <= 0; ien75 <= 0; end
				1: begin on75 <= 1; ien75 <= 1; end
				2: on75 <= 0;
				5: ien75 <= 1;
				6: ien75 <= 0;
				default: ;
			endcase
		end
	end
	if (ds_rd[2] && !cpu_a[0]) par <= ~par;
	if (rst) begin lp <= 0; lp_col <= 0; lp_row <= 0; areg <= 0; on75 <= 0; ien75 <= 0; par <= 0; hit5_old <= 0; end
end
always_comb begin
	if (v8275) crtc_q = cpu_a[0] ? {1'b0, ien75, irq75, 2'b00, on75, 2'b00} : par ? {2'b00, lp_row} : {1'b0, lp_col};
	else       crtc_q = !cpu_a[0] ? 8'hFF : areg == 5'h10 ? {6'd0, lp[9:8]} : areg == 5'h11 ? lp[7:0] : 8'h00;
end
endmodule
