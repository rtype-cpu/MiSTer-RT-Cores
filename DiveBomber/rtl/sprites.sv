//============================================================================
//  Sprites: 512 entries of 4 bytes, 16x16 pixels, 16 colours
//
//    0  X
//    1  7-4 colour, 3-0 code bits 11-8
//    2  code bits 7-0
//    3  Y
//
//  A later entry covers an earlier one. Sprites leave the picture at the right
//  side and wrap around from the bottom to the top.
//
//  On the board a gate array (MN53060KGB) with its own memory does this; how it
//  works inside is not known. Here each line is drawn into a line buffer while
//  the line before it is shown. The game rewrites the list during the first 28
//  lines of the vertical blank, and line 0 is not started before line 38.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sprites
(
	input             clk,
	input             ce_pix,
	input       [2:0] ph,

	input      [10:0] cpu_a,
	input       [7:0] cpu_d,
	input             cpu_we,
	output      [7:0] cpu_q,

	input       [8:0] h,
	input       [8:0] v,
	input             flip,

	output            rom_req,      // taken in phase 6 when not quiet
	output     [16:0] rom_addr,
	input             quiet,
	input      [15:0] rom_data,     // phases 4 and 5 of the next round

	output      [7:0] pix,          // colour and pen of pixel h, from phase 1
	output reg        late          // the last line had too many sprites
);

localparam [8:0] SWAP = 9'd264, LINES = 9'd264, SHOWN = 9'd224;

// ------------------------------------------------------------------ list
reg  [8:0] idx;
wire [7:0] q[4], cq[4];
genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : list
	dpram #(9, 8) ram
	(
		.clk(clk),
		.a_addr(cpu_a[10:2]), .a_din(cpu_d), .a_we(cpu_we && cpu_a[1:0] == g), .a_dout(cq[g]),
		.b_addr(idx), .b_dout(q[g])
	);
end endgenerate
assign cpu_q = cq[cpu_a[1:0]];

// ------------------------------------------------------------------ search
wire       swap = ce_pix && h == SWAP;
wire [8:0] v2   = (v >= LINES - 9'd2) ? v - (LINES - 9'd2) : v + 9'd2;

reg        buf_sel = 0;             // buffer being drawn
reg        active;
reg        looking, look_ok;        // look_ok: q belongs to idx
reg  [7:0] line;
wire [7:0] dy = line - q[3];

reg        pend;
reg [11:0] p_code;
reg  [3:0] p_col, p_row;
reg  [7:0] p_x;
reg        half;

assign rom_req  = pend;
assign rom_addr = {p_code, p_row, half};
wire   taken    = (ph == 3'd6) && pend && !quiet;

reg        t_go;                    // read under way
reg  [3:0] t_col;
reg  [8:0] t_x;
reg [15:0] lo;

reg  [3:0] d_cnt;                   // pixels left to draw
reg [31:0] d_bits;
reg  [3:0] d_col;
reg  [8:0] d_x;

always @(posedge clk) begin
	if (looking) begin
		look_ok <= 1;
		if (look_ok) begin
			if (dy[7:4] != 0 || !pend) begin
				look_ok <= 0;
				idx     <= idx + 1'd1;
				if (&idx) looking <= 0;
			end
			if (dy[7:4] == 0 && !pend) begin
				pend   <= 1;
				half   <= 0;
				p_code <= {q[1][3:0], q[2]};
				p_col  <= q[1][7:4];
				p_row  <= dy[3:0];
				p_x    <= q[0];
			end
		end
	end

	if (d_cnt != 0) begin
		d_cnt  <= d_cnt - 1'd1;
		d_x    <= d_x + 1'd1;
		d_bits <= {d_bits[30:0], 1'b0};
	end

	if (ph == 3'd4) lo <= rom_data;
	if (ph == 3'd5 && t_go) begin
		d_cnt  <= 4'd8;
		d_bits <= {rom_data, lo};
		d_col  <= t_col;
		d_x    <= t_x;
	end
	if (ph == 3'd6) begin
		t_go  <= taken;
		t_col <= p_col;
		t_x   <= {1'b0, p_x} + {5'd0, half, 3'd0};
		if (taken) begin
			half <= 1;
			if (half) pend <= 0;
		end
	end

	if (swap) begin
		buf_sel <= ~buf_sel;
		late    <= active && (looking || pend || t_go);
		active  <= v2 < SHOWN;
		looking <= v2 < SHOWN;
		look_ok <= 0;
		idx     <= 0;
		line    <= flip ? 8'd223 - v2[7:0] : v2[7:0];
		pend    <= 0;
		t_go    <= 0;
		d_cnt   <= 0;
	end
end

// ------------------------------------------------------------------ line buffers
wire [3:0] d_pen = {d_bits[31], d_bits[23], d_bits[15], d_bits[7]};
wire       d_we  = (d_cnt != 0) && (d_pen != 0) && !d_x[8];

wire [7:0] show_a  = h[7:0] ^ {8{flip}};
wire       wipe    = (ph == 3'd4) && !h[8];     // clear what has been shown

wire [7:0] b_q[2];
generate for (g = 0; g < 2; g = g + 1) begin : lines
	wire drawing = (buf_sel == g);
	dpram #(8, 8) ram
	(
		.clk(clk),
		.a_addr(drawing ? d_x[7:0] : show_a), .a_din(drawing ? {d_col, d_pen} : 8'd0),
		.a_we(drawing ? d_we : wipe), .a_dout(),
		.b_addr(show_a), .b_dout(b_q[g])
	);
end endgenerate

// taken before the pixel is wiped
reg [7:0] shown;
always @(posedge clk) if (ph == 3'd2) shown <= b_q[~buf_sel];
assign pix = shown;

endmodule
