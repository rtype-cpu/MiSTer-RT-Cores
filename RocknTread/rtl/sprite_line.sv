// Sprites, drawn a line ahead into a double line buffer.
//
// The list (1024 records of 8 words) is copied when copy is pulsed; record:
//   0  bit 0 flip x, 1 flip y, 2 shown, 7-4 priority
//   1  start pixel inside the page: y in 15-8, x in 7-0
//   2  15-12 colour, 11-0 page (256x256 pixels, stored as 32x32 tiles of 8x8)
//   3  height-1 in 15-8, width-1 in 7-0
//   4  y, 10 bits signed     5  x, 11 bits signed     6, 7 unused here
// The first record in the list is on top and the last one is never drawn.
// Drawing goes from the end of the list to the start and overwrites.
//
// Eight pixels (one graphics word) are written per clock, so the time goes
// to the graphics ROM alone.
module sprite_line #(
	parameter int PW = 6                 // page number bits in the ROM
) (
	input  logic         clk,
	input  logic         reset,

	input  logic         copy,
	output logic [12:0]  o_addr,         // list RAM, one clock latency
	input  logic [15:0]  o_data,

	input  logic         line_start,
	input  logic         fetch_on,
	input  logic [8:0]   line,
	input  logic [9:0]   hdisp,
	input  logic         ce_end,
	input  logic [8:0]   rd_x,
	input  logic         rd_on,          // a visible dot: cleared once shown

	output logic         rom_req,
	output logic [PW+12:0] rom_addr,     // in 8-byte units
	input  logic         rom_ok,
	input  logic [63:0]  rom_data,

	output logic [15:0]  pix,            // priority, colour, pen
	output logic         late,
	output logic [15:0]  dbg_words       // graphics words of the last line
);
	// ------------------------------------------------------------- list copy
	logic [13:0] cp;                     // [13] = idle
	logic [2:0]  cp_w; logic [9:0] cp_n; logic cp_v;
	logic [47:0] cp_sr;
	assign o_addr = cp[12:0];
	(* ramstyle = "M10K, no_rw_check" *) logic [95:0] list [0:1023];
	always_ff @(posedge clk) begin
		if (reset) cp <= 14'h2000;
		else if (copy) cp <= 0;
		else if (!cp[13]) cp <= cp + 14'd1;
		cp_v <= !cp[13]; cp_w <= cp[2:0]; cp_n <= cp[12:3];
	end
	logic [79:0] cp_hold;
	always_ff @(posedge clk) if (cp_v) begin
		if (cp_w < 5) cp_hold <= {o_data, cp_hold[79:16]};
		if (cp_w == 5) list[cp_n] <= {o_data, cp_hold};
	end

	// ------------------------------------------------------------- list scan
	logic [10:0] sc;                     // next record, [10] = done
	logic        s1_v, s2_v;
	logic [95:0] rec;
	logic        stall;
	logic        bank;
	logic [8:0]  ln;
	always_ff @(posedge clk) if (!stall) rec <= list[sc[9:0]];

	wire [15:0] ra = rec[15:0], rc = rec[31:16], rp = rec[47:32], rs = rec[63:48], ry = rec[79:64], rx = rec[95:80];
	// width and height stop at the page edge
	wire [8:0] hmax = 9'd256 - {1'b0, rc[15:8]}, wmax = 9'd256 - {1'b0, rc[7:0]};
	wire [8:0] h0 = {1'b0, rs[15:8]} + 9'd1, w0 = {1'b0, rs[7:0]} + 9'd1;
	wire [8:0] h  = (h0 > hmax) ? hmax : h0, w = (w0 > wmax) ? wmax : w0;
	wire signed [11:0] dy = $signed({3'b000, ln}) - $signed({{2{ry[9]}}, ry[9:0]});
	wire hit = ra[2] && (dy >= 0) && (dy < $signed({3'b000, h}));

	typedef struct packed {
		logic [7:0]  pc;                 // priority, colour
		logic [11:0] page;
		logic [7:0]  sy;                 // page line
		logic [7:0]  sx;                 // first page column
		logic [7:0]  ex;                 // last page column
		logic        fx;
		logic signed [11:0] x;           // screen x of the first (flipped: last) column
	} job_t;
	job_t s2, jq [0:7], job;
	logic [3:0] jn; logic [2:0] jw, jr;
	wire push = s2_v && !stall;
	logic pop;
	assign stall = (jn >= 6);
	always_ff @(posedge clk) begin
		if (reset || line_start) begin
			sc <= fetch_on && line_start ? 11'd1022 : 11'h400; ln <= line; s1_v <= 0; s2_v <= 0;
		end else if (!stall) begin
			if (!sc[10]) sc <= (sc == 0) ? 11'h400 : sc - 11'd1;
			s1_v <= !sc[10];
			s2_v <= s1_v && hit;
			s2.pc   <= {ra[7:4], rp[15:12]};
			s2.page <= rp[11:0];
			s2.sy   <= ra[1] ? rc[15:8] + h[7:0] - 8'd1 - dy[7:0] : rc[15:8] + dy[7:0];
			s2.sx   <= rc[7:0];
			s2.ex   <= 8'(rc[7:0] + w[7:0] - 8'd1);
			s2.fx   <= ra[0];
			s2.x    <= ra[0] ? $signed({rx[10], rx[10:0]}) + $signed({3'b0, w}) - 12'sd1 : $signed({rx[10], rx[10:0]});
		end
	end
	always_ff @(posedge clk) begin
		if (push) jq[jw] <= s2;
		if (reset || line_start) begin jn <= 0; jw <= 0; jr <= 0; end
		else begin
			if (push) jw <= jw + 3'd1;
			if (pop)  jr <= jr + 3'd1;
			jn <= jn + 4'(push) - 4'(pop);
		end
	end

	// ----------------------------------------------------------- draw a job
	// Granule g (page columns 8g..8g+7) lands at screen x base..base+7.
	typedef enum logic [1:0] {GET, SKIP, FETCH} dst_t;
	dst_t dst;
	logic [4:0] g;
	wire signed [12:0] base = job.fx ? 13'(job.x) + 13'(job.sx) - 13'({g, 3'd7}) : 13'(job.x) - 13'(job.sx) + 13'({g, 3'd0});
	wire off  = (base <= -13'sd8) || (base >= $signed({3'b0, hdisp}));
	wire last = (g == job.ex[7:3]);
	assign pop = (dst == GET) && (jn != 0) && !line_start;

	logic        wr_v;
	logic [63:0] wr_d; logic [7:0] wr_m; logic [7:0] wr_pc; logic signed [12:0] wr_base; logic wr_fx;
	logic [15:0] words;
	always_ff @(posedge clk) begin
		wr_v <= 0;
		if (reset) begin dst <= GET; rom_req <= 0; late <= 0; bank <= 0; words <= 0; dbg_words <= 0; end
		else if (line_start) begin
			if (dst != GET || jn != 0 || !sc[10]) late <= 1;
			dst <= GET; rom_req <= 0; bank <= ~bank; words <= 0; dbg_words <= words;
		end else case (dst)
			GET: if (jn != 0) begin job <= jq[jr]; g <= jq[jr].sx[7:3]; dst <= SKIP; end
			SKIP: if (off) begin
					if (last) dst <= GET; else g <= g + 5'd1;
				end else begin
					rom_addr <= {job.page[PW-1:0], job.sy[7:3], g, job.sy[2:0]};
					rom_req <= 1; dst <= FETCH;
				end
			FETCH: if (rom_ok) begin
				rom_req <= 0; words <= words + 16'd1;
				wr_v <= 1; wr_d <= rom_data; wr_pc <= job.pc; wr_base <= base; wr_fx <= job.fx;
				for (int i = 0; i < 8; i++)
					wr_m[i] <= ({g, 3'(i)} >= job.sx) && ({g, 3'(i)} <= job.ex) && (rom_data[8*i +: 8] != 0);
				if (last) dst <= GET; else begin g <= g + 5'd1; dst <= SKIP; end
			end
			default: dst <= GET;
		endcase
	end

	// ----------------------------------------------- line buffers, 8 lanes
	logic [15:0] q [0:1][0:7];
	genvar b, l;
	generate for (b = 0; b < 2; b++) begin : pg
		for (l = 0; l < 8; l++) begin : ln_
			(* ramstyle = "MLAB, no_rw_check" *) logic [15:0] m [0:63];
			wire fill = (bank == b);
			wire [2:0] i  = 3'(l) - wr_base[2:0];              // pixel of the granule for this lane
			wire [2:0] sb = wr_fx ? ~i : i;
			wire signed [12:0] px = wr_base + 13'(i);
			wire we = fill ? (wr_v && wr_m[sb] && px >= 0 && px < 13'sd512) : (ce_end && rd_on && rd_x[2:0] == 3'(l));
			wire [5:0]  wa = fill ? px[8:3] : rd_x[8:3];
			wire [15:0] wd = fill ? {wr_pc, wr_d[8*sb +: 8]} : 16'd0;
			always_ff @(posedge clk) begin
				if (we) m[wa] <= wd;
				q[b][l] <= m[rd_x[8:3]];
			end
		end
	end endgenerate
	logic [2:0] rl;
	always_ff @(posedge clk) rl <= rd_x[2:0];
	assign pix = q[~bank][rl];
endmodule
