// Sprites: 512 records of 8 bytes, drawn a line ahead into a double line
// buffer. The list is copied when the vertical blanking starts.
//
//   0-1 x, 2-3 y (signed, low byte first)
//   4   bit 7 off, 5 flip x, 4 flip y, 3 chain direction (1 down), 2-0 tiles - 1
//   5-6 tile number (14 bits)      7  bits 3-0 colour
//
// The last record is on top, so the list is drawn from the first one on and
// later records overwrite earlier ones. 16x16 dots, four planes.
module sprites #(
	parameter bit NO_FLIPX = 0           // simulation: leave out what MAME leaves out
) (
	input  logic         clk,
	input  logic         reset,

	input  logic         copy,
	output logic [8:0]   l_addr,       // list RAM, a whole record, one clock latency
	input  logic [63:0]  l_data,       // byte 0 in bits 7-0

	input  logic         line_start,
	input  logic         fetch_on,
	input  logic [8:0]   line,         // in the list's coordinates
	input  logic         ce_end,
	input  logic [8:0]   rd_x,
	input  logic         rd_on,        // a shown dot: cleared once used

	output logic         rom_req,
	output logic [17:0]  rom_addr,     // in 8-byte units
	input  logic         rom_ok,
	input  logic [63:0]  rom_data,

	output logic [7:0]   pix,          // colour, pen
	output logic         late,
	output logic [15:0]  dbg_words     // tiles read for the last line
);
	// ------------------------------------------------------------- list copy
	logic [9:0] cp;                      // [9] = idle
	logic       cp_v; logic [8:0] cp_n;
	assign l_addr = cp[8:0];
	(* ramstyle = "M10K, no_rw_check" *) logic [63:0] list [0:511];
	initial for (int i = 0; i < 512; i++) list[i] = 64'h0000_0080_0000_0000;
	always_ff @(posedge clk) begin
		if (reset) cp <= 10'h200;
		else if (copy) cp <= 0;
		else if (!cp[9]) cp <= cp + 10'd1;
		cp_v <= !cp[9]; cp_n <= cp[8:0];
		if (cp_v) list[cp_n] <= l_data;
	end

	// ------------------------------------------------------------- list scan
	logic [9:0]  sc;                     // next record, [9] = done
	logic        s1_v, s2_v, s3_v;
	logic [63:0] rec;
	logic        stall, bank;
	logic [8:0]  ln;
	always_ff @(posedge clk) if (!stall) rec <= list[sc[8:0]];

	typedef struct packed {
		logic [13:0] code;
		logic [3:0]  row;
		logic [15:0] x;
		logic [2:0]  n;                  // further tiles to the right
		logic        fx;
		logic [3:0]  col;
	} job_t;
	// step 2: distance from the sprite's top
	logic signed [16:0] dy2; logic [63:0] r2;
	wire  [7:0] a2 = r2[39:32];
	wire  [3:0] k2 = dy2[7:4];
	wire        in2 = !a2[7] && dy2 >= 0 && dy2 < (a2[3] ? 17'({a2[2:0], 4'hf}) + 17'sd1 : 17'sd16);
	job_t s3, jq [0:7], job;
	logic [3:0] jn; logic [2:0] jw, jr;
	wire  push = s3_v && !stall;
	logic pop;
	assign stall = jn >= 6;
	always_ff @(posedge clk) begin
		if (reset || line_start) begin
			sc <= (fetch_on && line_start && !reset) ? 10'd0 : 10'h200; ln <= line; s1_v <= 0; s2_v <= 0; s3_v <= 0;
		end else if (!stall) begin
			if (!sc[9]) sc <= sc + 10'd1;
			s1_v <= !sc[9];
			s2_v <= s1_v; r2 <= rec;
			dy2  <= $signed({8'd0, ln}) - $signed({rec[31], rec[31:16]});
			s3_v <= s2_v && in2;
			// down a chain the numbers go up, or down with flip y; across, flip x
			// puts the first tile on the right
			s3.code <= r2[53:40] + 14'(a2[3] ? (a2[4] ? 3'(a2[2:0] - k2[2:0]) : k2[2:0]) : (a2[5] && !NO_FLIPX ? a2[2:0] : 3'd0));
			s3.row  <= dy2[3:0] ^ {4{a2[4]}};
			s3.x    <= r2[15:0];
			s3.n    <= a2[3] ? 3'd0 : a2[2:0];
			s3.fx   <= a2[5] && !NO_FLIPX;
			s3.col  <= r2[59:56];
		end
	end
	always_ff @(posedge clk) begin
		if (push) jq[jw] <= s3;
		if (reset || line_start) begin jn <= 0; jw <= 0; jr <= 0; end
		else begin
			if (push) jw <= jw + 3'd1;
			if (pop)  jr <= jr + 3'd1;
			jn <= jn + 4'(push) - 4'(pop);
		end
	end

	// ----------------------------------------------------------- tiles of a job
	typedef enum logic [1:0] {GET, SKIP, FETCH} dst_t;
	dst_t dst;
	logic [2:0] left;
	wire signed [15:0] jx = job.x;
	wire off = (jx <= -16'sd16) || (jx >= 16'sd320);
	assign pop = (dst == GET) && (jn != 0) && !line_start;

	logic [2:0]  wr;                     // 4 = idle, else dots 4wr-4wr+3
	logic [63:0] wd; logic wfx; logic [3:0] wcol; logic signed [15:0] wx;
	logic [15:0] words;
	always_ff @(posedge clk) begin
		if (!wr[2]) begin wr <= wr + 3'd1; wx <= wx + 16'sd4; end
		if (reset) begin dst <= GET; rom_req <= 0; late <= 0; bank <= 0; words <= 0; dbg_words <= 0; wr <= 4; end
		else if (line_start) begin
			if (dst != GET || jn != 0 || !sc[9] || s1_v || s2_v || s3_v) late <= 1;
			dst <= GET; rom_req <= 0; bank <= ~bank; words <= 0; dbg_words <= words; wr <= 4;
		end else case (dst)
			GET: if (jn != 0) begin job <= jq[jr]; left <= jq[jr].n; dst <= SKIP; end
			SKIP: if (off) begin
					job.x <= job.x + 16'd16; job.code <= job.fx ? job.code - 14'd1 : job.code + 14'd1; left <= left - 3'd1;
					if (left == 0) dst <= GET;
				end else begin
					rom_addr <= {job.code, job.row};
					rom_req <= 1; dst <= FETCH;
				end
			FETCH: if (rom_ok) begin
				rom_req <= 0; words <= words + 16'd1;
				wr <= 0; wd <= rom_data; wfx <= job.fx; wcol <= job.col; wx <= jx;
				job.x <= job.x + 16'd16; job.code <= job.fx ? job.code - 14'd1 : job.code + 14'd1; left <= left - 3'd1;
				dst <= (left == 0) ? GET : SKIP;
			end
			default: dst <= GET;
		endcase
	end

	// ----------------------------------------------- line buffers, 4 lanes
	logic [7:0] q [0:1][0:3];
	genvar b, l;
	generate for (b = 0; b < 2; b = b + 1) begin : pg
		for (l = 0; l < 4; l = l + 1) begin : ln_
			(* ramstyle = "MLAB, no_rw_check" *) logic [7:0] m [0:127];
			wire fill = bank == 1'(b);
			wire [1:0] i = 2'(l) - wx[1:0];                    // which of the four dots this lane takes
			wire signed [15:0] px = wx + 16'(i);
			wire [3:0] d  = {wr[1:0], i} ^ {4{wfx}};           // dot of the tile
			wire [3:0] sb = 4'd15 - d;
			wire [3:0] pen = {wd[{2'd3, sb}], wd[{2'd1, sb}], wd[{2'd2, sb}], wd[{2'd0, sb}]};
			wire we = fill ? (!wr[2] && pen != 0 && px >= 0 && px < 16'sd320) : (ce_end && rd_on && rd_x[1:0] == 2'(l));
			wire [6:0] wa = fill ? px[8:2] : rd_x[8:2];
			always_ff @(posedge clk) begin
				if (we) m[wa] <= fill ? {wcol, pen} : 8'd0;
				q[b][l] <= m[rd_x[8:2]];
			end
		end
	end endgenerate
	logic [1:0] rl;
	always_ff @(posedge clk) rl <= rd_x[1:0];
	assign pix = q[~bank][rl];
endmodule
