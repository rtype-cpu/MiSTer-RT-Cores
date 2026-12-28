// One scrolling layer, prepared a line ahead in a double line buffer.
// Map entry: word 0 tile number, word 1 bits 3-0 colour. 8 bits a pixel,
// pen 0 is transparent. T16 selects 16x16 tiles.
module tile_layer #(
	parameter bit T16 = 1,
	parameter int CW  = 7,             // log2 of the map's columns
	parameter int RW  = 7,             // log2 of the map's rows
	parameter int GA  = 18             // graphics address bits, in 8-byte units
) (
	input  logic            clk,
	input  logic            reset,
	input  logic            line_start,
	input  logic            fetch_on,
	input  logic [8:0]      line,        // screen line to prepare
	input  logic [15:0]     scrollx,     // map x of screen x 0
	input  logic [15:0]     scrolly,
	input  logic [9:0]      hdisp,
	input  logic [8:0]      rd_x,

	output logic [CW+RW:0]  vaddr,
	input  logic [15:0]     vdata,

	output logic            rom_req,     // held until rom_ok
	output logic [GA-1:0]   rom_addr,
	input  logic            rom_ok,
	input  logic [63:0]     rom_data,

	output logic [11:0]     pix,         // colour, pen
	output logic            late
);
	typedef enum logic [2:0] {IDLE, V0, V1, V2, V3, ROM, DRAW} st_t;
	st_t st;
	localparam int TB = T16 ? 4 : 3;
	localparam logic [15:0] TMASK = 16'hffff << TB;
	logic        bank;
	logic [15:0] mx, my;
	logic signed [10:0] x;               // screen x of the pixel being written
	logic [15:0] tile;
	logic [3:0]  col;
	logic [63:0] row;
	logic [2:0]  n;
	logic        half;

	wire [CW+RW-1:0] ti = {my[TB +: RW], mx[TB +: CW]};
	always_ff @(posedge clk) begin
		if (reset) begin st <= IDLE; bank <= 0; rom_req <= 0; late <= 0; end
		else if (line_start) begin
			if (st != IDLE) late <= 1;
			bank <= ~bank; rom_req <= 0;
			mx <= scrollx & TMASK;
			my <= scrolly + 16'(line);
			x  <= -$signed({7'd0, T16 ? scrollx[3:0] : {1'b0, scrollx[2:0]}});
			half <= 0;
			st <= fetch_on ? V0 : IDLE;
		end else case (st)
			V0:  begin vaddr <= {ti, 1'b0}; st <= V1; end
			V1:  begin vaddr <= {ti, 1'b1}; st <= V2; end
			V2:  begin tile <= vdata; st <= V3; end
			V3:  begin
				col <= vdata[3:0];
				rom_addr <= T16 ? GA'({tile, my[3:0], 1'b0}) : GA'({tile, my[2:0]});
				rom_req <= 1; st <= ROM;
			end
			ROM: if (rom_ok) begin rom_req <= 0; row <= rom_data; n <= 0; st <= DRAW; end
			DRAW: begin
				row <= row >> 8; n <= n + 3'd1; x <= x + 11'sd1;
				if (n == 7) begin
					if (x >= $signed({1'b0, hdisp}) - 11'sd1) st <= IDLE;
					else if (T16 && !half) begin
						half <= 1; rom_addr[0] <= 1; rom_req <= 1; st <= ROM;
					end else begin
						half <= 0; mx <= mx + 16'(2**TB); st <= V0;
					end
				end
			end
			default: st <= IDLE;
		endcase
	end

	(* ramstyle = "M10K, no_rw_check" *) logic [11:0] buf_ [0:1023];
	always_ff @(posedge clk) begin
		if (st == DRAW && x >= 0 && x < 11'sd512) buf_[{bank, x[8:0]}] <= {col, row[7:0]};
		pix <= buf_[{~bank, rd_x}];
	end
endmodule
