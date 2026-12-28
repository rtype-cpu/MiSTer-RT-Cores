//============================================================================
//  Time Attacker (Shonan, about 1983)
//
//  Worked out from the game's program, MAME's notes and recordings of a board:
//
//  - 8 MHz crystal. Dots and the Z80 run at 4 MHz. A line has 256 dots and a
//    picture 256 lines: 15.625 kHz and 61.04 Hz.
//  - Three things interrupt the Z80. C000 tells which: bit 0 a new row of
//    bricks begins, bit 1 the timer of the bat's knob ran out, bit 2 the
//    picture ended. Writing C003, C001 (bit 7 rising) and C002 clears them.
//  - 4000 is the line counter with its two halves swapped. The program reads it
//    to learn which row of bricks to send to C004, and where the bat is.
//============================================================================
module board #(parameter DIV = 8)   // clocks per dot, fewer only to simulate faster
(
	input             clk,           // 32 MHz
	input             reset,
	input             pause,

	input             rom_wr,        // 0000 program, 1000 characters
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1, dsw2,
	input       [3:0] in_c000,       // coin, start 1, start 2, serve (1 is pressed)
	input             medal,         // C000 bit 3
	input       [7:0] bat1, bat2,    // 13..232
	output            player2_side,  // the board turned the picture for player 2

	input             osd_flip,
	input             black_bg,      // a jumper on the board: blue or black
	input signed [3:0] h_adj, v_adj,

	// Simulation only: interrupts and ports as MAME 0.276 has them
	input             mame, mame_irq,

	output            ce_pix,
	output reg  [2:0] rgb,           // red, green, blue
	output reg        grey,          // colour 0 is a half bright grey
	output            hblank, vblank, hsync, vsync,
	output            frame,         // one clock when the picture ends
	output signed [15:0] audio
);

// ---- clocks ----
reg [2:0] div = 0;
always @(posedge clk) div <= ce_pix ? 3'd0 : div + 1'd1;
assign ce_pix = (div == DIV - 1);
reg  halt = 0;
wire cen_cpu = ce_pix & ~halt;

wire [7:0] h, v;
wire       line;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line(line),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// The pause starts and ends at the same point of the picture. So it lasts whole pictures,
// no interrupt is lost or added, and the game goes on as if there was no pause.
always @(posedge clk) begin
	if (ce_pix && h == 8'd200 && v == 8'd244) halt <= pause;
	if (reset) halt <= 0;
end

// ---- registers ----
reg [7:0] c000, c001, bat_reg, ball_x, ball_y;
wire      game_flip = ~c001[5];
wire      flip = game_flip ^ osd_flip;
assign    player2_side = game_flip;

// x and y are places in the upright picture. Visible are x 24..223, y 13..244
wire [7:0] x = flip ? 8'd247 - h : h;
wire [7:0] y = flip ? 8'd1   - v : v;

// ---- Z80 ----
wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        mreq_n, iorq_n, m1_n, rd_n, wr_n, rfsh_n;
reg         irq_row = 0, irq_bat = 0, irq_vbl = 0, irq_m = 0;

T80s #(.Mode(0), .T2Write(1), .IOWait(1)) cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN(cen_cpu), .WAIT_n(1'b1),
	.INT_n(~(mame ? irq_m : (irq_row | irq_bat | irq_vbl))), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(rfsh_n),
	.HALT_n(), .BUSAK_n(), .OUT0(1'b0), .A(a), .DI(din), .DO(dout)
);

wire mwr = ~mreq_n & ~wr_n;
reg  mwr_old;
always @(posedge clk) mwr_old <= mwr;
wire wr = mwr & ~mwr_old;

wire sel_vram = (a[15:10] == 6'b010100);   // 5000-53FF
wire sel_cram = (a[15:10] == 6'b011100);   // 7000-73FF
wire sel_ram  = (a[15:10] == 6'b111000);   // E000-E3FF
wire sel_io   = (a[15:12] == 4'hC);

wire [7:0] rom_q, vram_q, cram_q, ram_q;
wire [7:0] code, attr, char_q;
// Text and shapes sit 16 dots further along when the board turns the picture: the program puts them two
// columns lower in an upright picture only (routine 0008), and only then do they fit bricks and hit tests
wire [4:0] tile_x = x[7:3] + (game_flip ? 5'd2 : 5'd0);
wire [9:0] tile = {y[7:3], tile_x};
dpram #(12) rom      (.clk(clk), .we_a(rom_wr & ~rom_addr[12]), .addr_a(rom_wr ? rom_addr[11:0] : a[11:0]), .din_a(rom_data), .dout_a(rom_q), .addr_b(12'd0), .dout_b());
dpram #(12) chars    (.clk(clk), .we_a(rom_wr &  rom_addr[12]), .addr_a(rom_addr[11:0]), .din_a(rom_data), .dout_a(), .addr_b({1'b0, code, y[2:0]}), .dout_b(char_q));
dpram #(10) ram      (.clk(clk), .we_a(wr & sel_ram),  .addr_a(a[9:0]), .din_a(dout), .dout_a(ram_q),  .addr_b(10'd0), .dout_b());
dpram #(10) code_ram (.clk(clk), .we_a(wr & sel_vram), .addr_a(a[9:0]), .din_a(dout), .dout_a(vram_q), .addr_b(tile), .dout_b(code));
dpram #(10) attr_ram (.clk(clk), .we_a(wr & sel_cram), .addr_a(a[9:0]), .din_a(dout), .dout_a(cram_q), .addr_b(tile), .dout_b(attr));

wire [7:0] bat = game_flip ? bat2 : bat1;
always @(*) begin
	din = 8'hFF;
	if (a[15:12] == 4'h0) din = rom_q;
	if (a[15:12] == 4'h4) din = mame ? bat : {y[3:0], y[7:4]};
	if (sel_vram)         din = vram_q;
	if (a[15:12] == 4'h6) din = dsw1;
	if (sel_cram)         din = cram_q;
	if (a[15:12] == 4'hA) din = dsw2;
	if (sel_io)           din = {in_c000, medal, mame ? 3'b110 : {irq_vbl, irq_bat, irq_row}};
	if (sel_ram)          din = ram_q;
end

// The row of bricks of each band of 16 lines, as sent this picture or the last
reg [7:0] bricks[16];
always @(posedge clk) if (wr && sel_io && a[2:0] == 3'd4) bricks[y[7:4]] <= dout;

assign frame = line && (v == 8'd244);
always @(posedge clk) begin
	if (wr & sel_io) case (a[2:0])
		0: c000    <= dout;
		1: c001    <= dout;
		5: bat_reg <= dout;
		6: ball_x  <= dout;
		7: ball_y  <= dout;
		default: ;
	endcase

	if (wr & sel_io) begin
		if (a[2:0] == 3'd3) irq_row <= 0;
		if (a[2:0] == 3'd2) irq_vbl <= 0;
		if (a[2:0] == 3'd1 && dout[7] && !c001[7]) irq_bat <= 0;
	end
	if (ce_pix && h == 0 && !halt) begin
		if (y[3:0] == {4{flip}}) irq_row <= 1;
		if (y == bat)            irq_bat <= 1;
		if (v == 8'd245)         irq_vbl <= 1;
	end

	if (mame_irq) irq_m <= 1;
	else if (~iorq_n & ~m1_n) irq_m <= 0;

	if (reset) begin
		c000 <= 0; c001 <= 8'h20; bat_reg <= 0; ball_x <= 0; ball_y <= 0;
		irq_row <= 0; irq_bat <= 0; irq_vbl <= 0; irq_m <= 0;
	end
end

// ---- picture ----
// Sizes of ball and bat follow from the program: it moves both by their own size
// when the picture is turned, and its hit tests fit the same sizes. For player 2
// the registers hold the far edge, so that is taken off again.
wire [7:0] bx = ball_x - 8'd8 - (game_flip ? 8'd4 : 8'd0);
wire [7:0] by = ball_y        - (game_flip ? 8'd4 : 8'd0);
wire [7:0] bat_len = c001[4] ? 8'd7 : 8'd14;
wire [7:0] py = bat_reg - (game_flip ? bat_len : 8'd0);
wire [7:0] dx = x - bx, dy = y - by, dp = y - py;
wire ball_on = (dx < 8'd4) && (dy < 8'd4);
wire bat_on  = !c001[3] && (x[7:2] == 6'd9 && x[1] || x[7:1] == 7'd20) && (dp < bat_len);

wire wall_on = (x < 8'd216 && ((y >= 8'd16 && y < 8'd20) || (y >= 8'd238 && y < 8'd242))) ||
               (x >= 8'd216 && x < 8'd222 && y >= 8'd16 && y < 8'd242) ||
               (c001[3] && (x[7:2] == 6'd9 && x[1] || x[7:1] == 7'd20) && y >= 8'd16 && y < 8'd242);

wire [4:0] brx = x[4:0] - 5'd24;                    // x 152..183
wire [7:0] row = bricks[y[7:4]];
wire brick_on = (x >= 8'd152 && x < 8'd184) && (brx[1:0] != 2'd3) && (y[3:0] != 4'd15) &&
                (y[7:4] != 4'd0) && (y[7:4] != 4'd15) && row[brx[4:2]];

always @(posedge clk) if (ce_pix) begin
	grey <= 0;
	if (ball_on | bat_on | wall_on) rgb <= 3'b111;
	else if (brick_on) rgb <= c001[6] ? 3'b100 : brx[4] ? 3'b110 : 3'b010;
	else if (char_q[~x[2:0]]) begin
		rgb  <= {attr[1], attr[2], attr[3]};
		grey <= (attr[3:1] == 0);
	end
	else rgb <= {2'b00, ~black_bg};
end

sound sound
(
	.clk(clk), .reset(reset), .ce_pix(ce_pix), .line_in(line), .v(v), .gate(c000[3:0]), .halt(halt), .audio(audio)
);
endmodule
