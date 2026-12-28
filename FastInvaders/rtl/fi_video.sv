// Picture store and picture output.
// The board makes 50.1 Hz (8275 version 50.9 Hz). Here it writes its picture into a store, and a sync generator of its own shows the
// newest picture at 55.02 Hz and 15.625 kHz. So nothing the program writes into its CRT chip can reach the monitor.
module fi_video
(
	input  logic        clk,            // 48 MHz
	input  logic        v8275,
	input  logic        rate50,         // 1 = the board's own picture rate
	input  logic        smooth,         // 1 = one game frame for each shown frame (the game runs about 10 % / 8 % faster)
	input  logic        flip,
	input  logic  [3:0] hpos,           // signed, steps of 2 dots
	input  logic  [4:0] vpos,           // lines: 0 to 8, then 9 to 31 = -23 to -1
	input  logic        narrow,         // 1 = 292 shorter lines a picture at 54.94 Hz; goes before rate50
	input  logic        stop,           // hold the board: starts and ends at the end of a board frame
	output logic        ce,             // one dot of the board
	output logic        held = 0,

	input  logic  [9:0] h,              // from the board, valid with ce
	input  logic  [8:0] v,
	input  logic        px,
	input  logic        frame_end,

	output logic        ce_pix,
	output logic        hblank, vblank, hsync, vsync, pix
);

// ---------------------------------------------------------------- output raster: 768 dots of 12 MHz a line, 640 x 266 shown
logic [1:0] div = 0;
logic [9:0] hc = 0;
logic [8:0] vc = 0, vlast = 9'd283;
logic [9:0] hlast = 10'd767;
logic       r50 = 0, r75 = 0, nar = 0;     // the settings in use, taken over at the end of a picture
wire        pe = div == 3;
wire        o_line = hc == hlast;
wire        o_frame = pe && o_line && vc == vlast;
always_ff @(posedge clk) begin
	div <= div + 2'd1;
	if (pe) begin
		hc <= o_line ? 10'd0 : hc + 10'd1;
		if (o_line) vc <= vc == vlast ? 9'd0 : vc + 9'd1;
	end
	if (o_frame) begin
		nar <= narrow; r50 <= rate50 && !narrow; r75 <= v8275;
		hlast <= narrow ? 10'd747 : 10'd767;            // 16.043 kHz : 15.625 kHz
		vlast <= narrow ? 9'd291 : !rate50 ? 9'd283 : v8275 ? 9'd306 : 9'd311;
	end
end

// ---------------------------------------------------------------- speed of the board
// 11.5 MHz / 48 MHz = 23 / 96 (exact for the 6845 version at 50.08 Hz, where 312 lines need just one frame of the board)
logic [15:0] num, den, acc = 0;
logic        ce_run;
always_comb begin
	if (r50 && r75)          {num, den} = {16'd294, 16'd1228};
	else if (smooth && nar)  {num, den} = {v8275 ? 16'd3528 : 16'd3588, 16'd13651};
	else if (smooth && !r50) {num, den} = v8275 ? {16'd147, 16'd568} : {16'd299, 16'd1136};
	else                     {num, den} = {16'd23, 16'd96};
end
assign ce = ce_run && !held;
always_ff @(posedge clk) begin
	if (acc >= den) begin acc <= 0; ce_run <= 0; end          // only after a change of the menu setting
	else if (acc + num >= den) begin acc <= acc + num - den; ce_run <= 1; end
	else begin acc <= acc + num; ce_run <= 0; end
	if (ce && frame_end && stop) held <= 1;
	else if (held && !stop && o_frame) held <= 0;
end

// ---------------------------------------------------------------- three pictures of 266 x 40 words
logic [15:0] mem[32768];
logic [15:0] rq;
logic [14:0] ra;
logic [15:0] sh;
logic [14:0] w_base = 0;
logic  [1:0] wbuf = 0, last = 1, rbuf = 1, rnext, wnext;
always_comb begin
	rnext = rbuf;
	if (o_frame) rnext = !flip && !held && v >= 22 ? wbuf : last;       // the picture being written, once it is safely ahead
	case (1'b1)
		wbuf != 0 && rnext != 0: wnext = 0;
		wbuf != 1 && rnext != 1: wnext = 1;
		default:                 wnext = 2;
	endcase
end
function automatic logic [14:0] start(input logic [1:0] b); return b == 0 ? 15'd0 : b == 1 ? 15'd10640 : 15'd21280; endfunction
logic        we;
logic [14:0] wa;
logic [15:0] wd;
always_ff @(posedge clk) begin
	we <= 0;
	if (ce) begin
		sh <= {sh[14:0], px};
		if (h[3:0] == 15 && h < 640 && v < 266) begin we <= 1; wd <= {sh[14:0], px}; wa <= start(wbuf) + 15'(v * 6'd40) + 15'(h[9:4]); end
		if (frame_end) begin last <= wbuf; wbuf <= wnext; end
	end
	rbuf <= rnext;
	if (we) mem[wa] <= wd;
	rq <= mem[ra];
end

// ---------------------------------------------------------------- reading, one dot ahead of the output registers
logic [8:0] rv;
always_ff @(posedge clk) begin
	rv <= flip ? 9'd265 - vc : vc;
	ra <= start(rbuf) + 15'(rv * 6'd40) + 15'(flip ? 6'(6'd39 - hc[9:4]) : hc[9:4]);
end

// a new position is approached one step a picture, at the end of the picture, far from both syncs
logic signed [3:0] hp = 0;
logic signed [5:0] vp = 0;
wire signed  [5:0] vt = vpos <= 8 ? $signed({1'b0, vpos}) : $signed({1'b1, vpos});     // menu: 0, +1 to +8, -23 to -1
wire signed  [4:0] hd = 5'($signed(hpos)) - 5'(hp);
always_ff @(posedge clk) if (o_frame) begin
	if (hd != 0) hp <= hd[4] ? hp - 4'sd1 : hp + 4'sd1;
	if (vp != vt) vp <= vt < vp ? vp - 6'sd1 : vp + 6'sd1;
end
// first dot of the line sync and first line of the picture sync. Both always lie whole in the blank: where the picture sync
// starts before line 266, the blank starts there too and up to 9 lines at the end of the picture are not shown.
wire signed [6:0] hfp = (nar ? 7'sd14 : 7'sd28) + {{2{hp[3]}}, hp, 1'b0};
wire signed [6:0] vfp = (nar ? 7'sd14 : !r50 ? 7'sd6 : r75 ? 7'sd18 : 7'sd20) + 7'(vp);
wire [9:0] hs0 = 10'd640 + (hfp < 2 ? 10'd2 : 10'(hfp));
wire [8:0] vs0 = 9'd266 + (vfp < -9 ? -9'sd9 : 9'(vfp));
wire [8:0] vb0 = vs0 < 266 ? vs0 : 9'd266;
assign ce_pix = div == 1;                       // the registers below change at 0, so they stand still around it
always_ff @(posedge clk) if (pe) begin
	hblank <= hc >= 640;
	vblank <= vc >= vb0;
	hsync  <= hc >= hs0 && hc < hs0 + 10'd56;
	if (hc == hs0) vsync <= vc >= vs0 && vc < vs0 + 9'd3;
	pix    <= rq[flip ? hc[3:0] : ~hc[3:0]];
end
endmodule
