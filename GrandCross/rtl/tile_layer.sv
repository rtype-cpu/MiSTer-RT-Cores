// One scrolling layer, prepared a line ahead in a double line buffer.
//   T16 = 1: 32x32 tiles of 16x16. Word 0 tile number, word 1 colour in
//            bits 5-0, flip x in 8, flip y in 9.
//   T16 = 0: 64x64 tiles of 8x8. One word: colour in 15-12, tile in 11-0.
// 4 bits a dot, the left dot in the top bits of the word. Pen 0 is clear.
module tile_layer #(
	parameter bit T16 = 1
) (
	input  logic         clk,
	input  logic         reset,
	input  logic         line_start,
	input  logic         fetch_on,
	input  logic [8:0]   line,         // map line without the scroll
	input  logic [8:0]   scrollx, scrolly,
	input  logic [8:0]   rd_x,

	output logic [11:0]  vaddr,
	input  logic [15:0]  vdata,

	output logic         rom_req,      // held until rom_ok
	output logic [15:0]  rom_addr,     // in 8-byte units
	input  logic         rom_ok,
	input  logic [63:0]  rom_data,

	output logic [9:0]   pix,          // colour, pen
	output logic         late
);
	typedef enum logic [2:0] {IDLE, V0, V1, V2, V3, ROM, DRAW} st_t;
	st_t st;
	localparam int TB = T16 ? 4 : 3;
	logic        bank;
	logic [8:0]  mx, my;
	logic signed [10:0] x;             // screen x of the dot being drawn
	logic [15:0] tile;
	logic [5:0]  col;
	logic        fx;
	logic [63:0] row;
	logic [3:0]  n;

	wire [9:0]  ti16 = {my[8:4], mx[8:4]};
	wire [11:0] ti8  = {my[8:3], mx[8:3]};
	wire [3:0]  fy   = my[3:0] ^ {4{vdata[9]}};
	wire [3:0]  dot  = n ^ {4{fx}};
	wire [3:0]  pen  = row[{dot[3:2], ~dot[1:0], 2'b00} +: 4];
	always_ff @(posedge clk) begin
		if (reset) begin st <= IDLE; bank <= 0; rom_req <= 0; late <= 0; end
		else if (line_start) begin
			if (st != IDLE) late <= 1;
			bank <= ~bank; rom_req <= 0;
			mx <= scrollx;
			my <= scrolly + line;
			x  <= -$signed({7'd0, T16 ? scrollx[3:0] : {1'b0, scrollx[2:0]}});
			st <= fetch_on ? V0 : IDLE;
		end else case (st)
			V0:  begin vaddr <= T16 ? {1'b0, ti16, 1'b0} : ti8; st <= V1; end
			V1:  begin vaddr[0] <= T16 ? 1'b1 : vaddr[0]; st <= V2; end
			V2:  begin tile <= vdata; st <= V3; end
			V3:  begin
				if (T16) begin
					col <= vdata[5:0]; fx <= vdata[8];
					rom_addr <= {tile[11:0], fy};
				end else begin
					col <= {2'b00, tile[15:12]}; fx <= 0;
					rom_addr <= {2'b00, tile[11:0], my[2:1]};
				end
				rom_req <= 1; st <= ROM;
			end
			ROM: if (rom_ok) begin
				rom_req <= 0; n <= 0; st <= DRAW;
				row <= (!T16 && my[0]) ? {32'd0, rom_data[63:32]} : rom_data;
			end
			DRAW: begin
				n <= n + 4'd1; x <= x + 11'sd1;
				if (n[2:0] == 7 && (n[3] || !T16)) begin
					mx <= mx + 9'(2**TB);
					st <= (x >= 11'sd319) ? IDLE : V0;
				end
			end
			default: st <= IDLE;
		endcase
	end
	(* ramstyle = "M10K, no_rw_check" *) logic [9:0] buf_ [0:1023];
	always_ff @(posedge clk) begin
		if (st == DRAW && x >= 0) buf_[{bank, x[8:0]}] <= {col, pen};
		pix <= buf_[{~bank, rd_x}];
	end
endmodule
