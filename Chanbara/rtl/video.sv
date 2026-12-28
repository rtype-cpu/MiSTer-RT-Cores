//============================================================================
//  Chanbara, picture
//
//  Text layer 32 x 32 of 8 x 8 dots, 4 colours. Background 16 x 32 of 16 x 16
//  dots, 8 colours, moved along the long side of the monitor. 32 sprites of
//  16 x 16 or 16 x 32 dots, 8 colours.
//
//  turn inverts both counters, so the whole picture is turned by 180 degrees.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input       [2:0] div,          // 0-7 in every dot
	input       [8:0] h,
	input       [8:0] v,
	input             turn,
	input       [8:0] scroll,

	output reg  [9:0] txt_a,        // text codes and colours
	input       [7:0] txt_code,
	input       [7:0] txt_attr,
	output reg  [8:0] bg_a,         // background codes and colours
	input       [7:0] bg_code,
	input       [7:0] bg_attr,
	output reg  [7:0] obj_a,        // sprite list
	input       [7:0] obj_q,

	output     [12:0] txt_rom_a,    // CP12
	input       [7:0] txt_rom_q,
	output     [13:0] bg_rom_a,     // CP13
	input       [7:0] bg_rom_q,
	output     [12:0] bg_rom2_a,    // CP14
	input       [7:0] bg_rom2_q,
	output     [15:0] obj_rom_a,    // CP03-05, CP06-08 and CP09-11 together
	input      [23:0] obj_rom_q,

	output reg  [7:0] pen           // colour of the dot h, ready at div 4
);

wire       ce     = (div == 3'd7);
wire [7:0] mirror = {8{turn}};

// ---------------------------------------------------------------- layers

// The 8 dots that come next are read while 8 dots are shown
wire       wrap = (h[8:3] == 6'd47);
wire [4:0] col  = (wrap ? 5'd0 : h[7:3] + 1'd1) ^ mirror[4:0];
wire [8:0] vn   = (v == 9'd271) ? 9'd0 : v + 1'd1;
wire [7:0] ty   = (wrap ? vn[7:0] : v[7:0]) ^ mirror;
wire [8:0] by   = {1'b0, ty} + scroll;

reg        half;                    // second 4 of the 8 dots
reg  [7:0] t_hi, t_lo, n_t_hi, n_t_lo;
reg  [7:0] b_2, b_1, b_0, n_b_2, n_b_1, n_b_0;
reg  [4:0] t_col, n_t_col, b_col, n_b_col;

// A tile can be mirrored from top to bottom
wire       b_a4 = ~(col[0] ^ half);
wire [3:0] b_y  = by[3:0] ^ {4{bg_attr[0]}};

assign txt_rom_a = {~half, txt_attr[0], txt_code, ty[2:0]};
assign bg_rom_a  = {~half, bg_code, b_a4, b_y};
assign bg_rom2_a = {~half, bg_code[6:0], b_a4, b_y};
wire [3:0] plane2 = bg_code[7] ? bg_rom2_q[7:4] : bg_rom2_q[3:0];

wire [5:0] step = {h[2:0], div};
always @(posedge clk) begin
	case (step)
		6'd0:  begin txt_a <= {ty[7:3], col}; bg_a <= {by[8:4], col[4:1]}; half <= 0; end
		6'd16: begin
			n_t_hi[7:4] <= txt_rom_q[7:4];           n_t_lo[7:4] <= txt_rom_q[3:0];
			n_b_2[7:4]  <= plane2;
			n_b_1[7:4]  <= bg_rom_q[7:4]; n_b_0[7:4] <= bg_rom_q[3:0];
			half <= 1;
		end
		6'd32: begin
			n_t_hi[3:0] <= txt_rom_q[7:4];           n_t_lo[3:0] <= txt_rom_q[3:0];
			n_b_2[3:0]  <= plane2;
			n_b_1[3:0]  <= bg_rom_q[7:4]; n_b_0[3:0] <= bg_rom_q[3:0];
			n_t_col <= txt_attr[5:1]; n_b_col <= bg_attr[5:1];
		end
		6'd63: begin
			t_hi <= n_t_hi; t_lo <= n_t_lo; t_col <= n_t_col;
			b_2  <= n_b_2;  b_1  <= n_b_1;  b_0   <= n_b_0;  b_col <= n_b_col;
		end
		default: ;
	endcase
end

wire [2:0] dot = ~h[2:0] ^ mirror[2:0];
wire [1:0] t_pen = {t_hi[dot], t_lo[dot]};
wire [2:0] b_pen = {b_2[dot], b_1[dot], b_0[dot]};

// ---------------------------------------------------------------- sprites

// The line after this one is drawn into one of two line stores while the other is shown.
// The list is worked from its end to its start, and the first sprite on a dot stays.
wire [7:0] line = vn[7:0] ^ mirror;

localparam IDLE = 3'd0, READ = 3'd1, TEST = 3'd2, WAIT = 3'd3, DRAW = 3'd4, NEXT = 3'd5;
reg  [2:0] state = IDLE;
reg  [2:0] n;
reg  [4:0] num;
reg  [7:0] attr, code, sy, sx, attr2;
reg        half2;
reg  [3:0] cnt;
reg  [7:0] s2, s1, s0;
reg  [1:0] phase = 0;

wire       tall = attr[4];
wire [8:0] top  = {1'b0, 8'd240 - sy} - (tall ? 9'd16 : 9'd0);
wire [8:0] row9 = {1'b0, line} - top;
wire       hit  = attr[0] && row9[8:5] == 0 && (tall || !row9[4]);
wire [4:0] row  = row9[4:0] ^ {5{attr[1]}};
wire [10:0] full = {attr2[5], attr2[4], attr2[6], code[7:1], tall ? row[4] : code[0]};
wire       hflip = attr[2];

assign obj_rom_a = {full, ~(half2 ^ hflip), row[3:0]};
wire [7:0] x0 = 8'd240 - sx;
wire [8:0] x  = {1'b0, x0} + {5'd0, half2, cnt[2:0]};
wire [2:0] bitn = ~cnt[2:0] ^ {3{hflip}};
wire [2:0] s_pen = (full[10:9] == 2'd3) ? 3'd0 : {s2[bitn], s1[bitn], s0[bitn]};

reg         w_en;
reg   [7:0] w_x;
reg   [7:0] w_d;
wire  [7:0] lb_q[0:1];
wire        shown = v[0];           // store that is on the screen
wire  [7:0] show_x = h[7:0] ^ mirror;

// Port A shows and then clears, port B draws.
wire  [7:0] lb_old[0:1];
genvar g;
generate for (g = 0; g < 2; g = g + 1) begin : store
	dpram2 #(8, 8) ram
	(
		.clk(clk),
		.a_addr(show_x), .a_din(8'd0), .a_we(shown == g && !h[8] && div == 3'd5), .a_dout(lb_q[g]),
		.b_addr(w_en ? w_x : x[7:0]), .b_din(w_d), .b_we(w_en && shown != g), .b_dout(lb_old[g])
	);
end endgenerate

always @(posedge clk) begin
	w_en <= 0;
	case (state)
		IDLE: if (h == 9'd0 && div == 3'd0) begin num <= 5'd31; n <= 0; state <= READ; end
		READ: begin
			// address, then two clocks until the byte is there
			case (n)
				3'd0: obj_a <= {1'b0, num, 2'd0};
				3'd1: obj_a <= {1'b0, num, 2'd1};
				3'd2: begin obj_a <= {1'b0, num, 2'd2}; attr <= obj_q; end
				3'd3: begin obj_a <= {1'b0, num, 2'd3}; code <= obj_q; end
				3'd4: begin obj_a <= {1'b1, num, 2'd0}; sy <= obj_q; end
				3'd5: sx <= obj_q;
				3'd6: attr2 <= obj_q;
				default: state <= TEST;
			endcase
			n <= n + 1'd1;
		end
		TEST: begin half2 <= 0; cnt <= 0; state <= hit ? WAIT : NEXT; end
		WAIT: begin                 // the ROM needs one clock after the address
			cnt <= cnt + 1'd1;
			if (cnt == 4'd2) begin {s2, s1, s0} <= obj_rom_q; cnt <= 0; state <= DRAW; end
		end
		DRAW: begin                 // write the dot before, read what is there, decide
			if (phase != 2'd2) phase <= phase + 1'd1;
			else begin
				phase <= 0;
				w_x   <= x[7:0];
				w_d   <= {attr2[7], attr2[3:0], s_pen};
				w_en  <= (s_pen != 0) && !x[8] && (shown ? lb_old[0][2:0] : lb_old[1][2:0]) == 0;
				cnt   <= cnt + 1'd1;
				if (cnt == 4'd7) begin
					cnt <= 0; half2 <= 1;
					state <= half2 ? NEXT : WAIT;
				end
			end
		end
		default: begin n <= 0; num <= num - 1'd1; state <= (num == 0) ? IDLE : READ; end
	endcase
end

// ---------------------------------------------------------------- which one is seen

// A sprite with its high bit set is over the background, others only show where the
// background has its colour 0. The text is over everything.
reg [7:0] obj;
always @(posedge clk) begin
	if (div == 3'd2) obj <= lb_q[shown];
	if (div == 3'd3)
		pen <= (t_pen != 0) ? 8'h40 + {1'b0, t_col, t_pen} :
		       (obj[2:0] != 0 && (obj[7] || b_pen == 0)) ? {1'b1, obj[6:0]} : {b_col, b_pen};
end

endmodule
