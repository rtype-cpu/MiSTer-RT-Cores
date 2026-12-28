//
// Picture: 440 x 260 dots at 6.875 MHz, 320 x 200 of them visible, one byte per dot, 256 colours of 18 bits.
// 15.625 kHz, 60.096 Hz. These are the values that the program gives to the 6845 on the board (55 characters of 8 dots,
// sync at character 45 for 4 and at line 224 for 16); here they are fixed, so that the output is right from power on.
// The raster never stops.
//
module video
(
	input             clk,
	input             reset,        // clears nothing here but the palette mask
	output reg        ce_pix,
	output reg        frame,        // one clock, end of the last visible line
	output reg        line,         // one clock for each line

	// picture memory
	output reg [14:0] vaddr,
	input      [15:0] vdata,

	// colour chip
	input             dac_sel,      // one clock for each write
	input       [2:0] dac_a,        // 0 index, 1 data, 2 mask
	input       [7:0] dac_d,

	input             flip,
	input signed [3:0] h_adj, v_adj,

	// pointer: place on the upright picture (200 x 320) and its colour
	input             ptr_on,
	input       [7:0] ptr_x,
	input       [8:0] ptr_y,
	input      [23:0] ptr_rgb,
	input             ptr_down,

	// The program keeps the colour that the player has chosen in colour 11 (the bells of the clock show it)
	output reg [23:0] cur_rgb = 24'hFFFFFF,
	output reg        cur_wr,       // one clock: written on its own, so the paint game is on
	output reg        cur_on = 0,   // the last palette of all colours came before that

	output reg        hblank, vblank, hsync, vsync,
	output reg [23:0] rgb
);

////////////////////   RASTER   ////////////////////

reg [2:0] div = 0;
reg [8:0] h = 0, v = 0;
reg signed [3:0] ha = 0, va = 0;
always @(posedge clk) begin
	div    <= div + 1'd1;
	ce_pix <= div == 2;             // picture and syncs change at div 6, so they are steady 4 clocks before and after this
	frame  <= div == 7 && h == 439 && v == 199;
	line   <= div == 7 && h == 439;
	if (div == 7) begin
		h <= h + 1'd1;
		if (h == 439) begin
			h <= 0; v <= v == 259 ? 9'd0 : v + 1'd1;
			if (v == 199) begin ha <= h_adj; va <= v_adj; end   // new positions are taken once a picture
		end
	end
end
wire [8:0] hs_at = 9'd360 - {{4{ha[3]}}, ha, 1'b0} - {{5{ha[3]}}, ha};  // 3 dots for each step: 339 to 384
wire [8:0] vs_at = 9'd224 - {{5{va[3]}}, va};                           // 217 to 232

////////////////////   PICTURE   ////////////////////

// One dot takes 8 clocks: place, memory, colour number, colour.
wire [8:0] x = flip ? 9'd319 - h : h;
wire [7:0] y = flip ? 8'd199 - v[7:0] : v[7:0];
reg  [7:0] mask = 8'hFF, index = 0, pix;
reg  [1:0] part = 0;
reg [11:0] first;
reg        pal_we = 0, own = 0;
reg  [7:0] pal_wa;
reg [17:0] pal_d;
wire [17:0] pal_q;
ram8 #(8, 18) pal (.clk(clk), .a_addr(pal_wa), .a_din(pal_d), .a_we(pal_we), .a_q(), .b_addr(pix), .b_q(pal_q));

wire [13:0] row = {y[7:3], 8'd0} + {2'd0, y[7:3], 6'd0};      // 320 bytes for each row of 8 lines
always @(posedge clk) begin
	if (div == 0) vaddr <= {y[2:0], 12'd0} + {2'd0, row[13:1]} + {7'd0, x[8:1]};
	if (div == 2) pix <= (x[0] ? vdata[15:8] : vdata[7:0]) & mask;

	pal_we <= 0;
	if (dac_sel) case (dac_a)
		0: begin index <= dac_d; part <= 0; own <= dac_d == 11; end
		1: begin
			part <= part == 2 ? 2'd0 : part + 1'd1;
			first <= {first[5:0], dac_d[5:0]};
			if (part == 2) begin pal_we <= 1; pal_wa <= index; pal_d <= {first, dac_d[5:0]}; index <= index + 1'd1; end
		end
		2: mask <= dac_d;
		default: ;
	endcase
	cur_wr <= 0;
	if (pal_we && pal_wa == 11) begin
		cur_rgb <= {pal_d[17:12], pal_d[17:16], pal_d[11:6], pal_d[11:10], pal_d[5:0], pal_d[5:4]};
		cur_on <= own; cur_wr <= own;
	end
	if (reset) begin mask <= 8'hFF; part <= 0; own <= 0; cur_on <= 0; end
end

////////////////////   POINTER (added)   ////////////////////

// An arrow of 9 x 13 dots, its tip on the place that is touched. Black edge; inside the chosen colour; white edge when pressed.
reg [8:0] dx, dy;
reg [1:0] arrow;            // 0 nothing, 1 edge, 2 inside
wire [7:0] px = 8'd199 - y;
always @(posedge clk) begin
	if (div == 0) begin dx <= {1'b0, px} - {1'b0, ptr_x}; dy <= x - ptr_y; end
	if (div == 1) begin
		arrow <= 0;
		if (ptr_on && dx < 9 && dy < 13) begin
			// the triangle: as wide as it is deep, down to line 8; then the short stem
			if (dy < 9 && dx <= dy) arrow <= (dx == 0 || dx == dy || dy == 8) ? 2'd1 : 2'd2;
			if (dy >= 8 && dx >= 2 && dx <= 5) arrow <= (dx == 2 || dx == 5 || dy == 12) ? 2'd1 : 2'd2;
			if (dy == 8 && dx < 2) arrow <= 2'd1;
		end
	end
end

////////////////////   OUTPUT   ////////////////////

wire hb = h >= 320, vb = v >= 200;
always @(posedge clk) if (div == 6) begin
	hblank <= hb; vblank <= vb;
	hsync  <= h >= hs_at && h < hs_at + 9'd32;
	// the vertical sync starts and ends with a line
	if (h == 0) vsync <= v >= vs_at && v < vs_at + 9'd16;
	rgb <= hb | vb ? 24'd0 :
	       arrow == 1 ? {24{ptr_down}} :
	       arrow == 2 ? ptr_rgb :
	       {pal_q[17:12], pal_q[17:16], pal_q[11:6], pal_q[11:10], pal_q[5:0], pal_q[5:4]};
end
endmodule
