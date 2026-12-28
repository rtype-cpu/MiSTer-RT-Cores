// Picture: 512 x 400 at 15.74 kHz. Either 400 lines interlaced, or 200 lines with pairs of lines mixed.
// The two pages lie in SDRAM; each line has 512 bytes of the lower layer, then 512 of the upper one.
module video(
	input             clk,            // 48 MHz
	input             clk_ram,        // 96 MHz
	input             reset,
	input             single,         // 200 lines
	input             flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,        // 0 off, 1 6 %, 2 12 %, 3 16 % shorter lines
	input             page,           // shown page

	output reg        v_req,
	output reg [10:0] v_line,
	input             v_ack,
	input             v_we,           // clk_ram
	input       [8:0] v_wa,
	input      [15:0] v_wd,

	output reg  [8:0] pal_a,
	input      [15:0] pal_q,

	output reg        ce_pix,
	output reg [23:0] rgb,
	output reg [23:0] rgb_a, rgb_b,   // both lines of the pair, for the rotated HDMI picture
	output reg        hblank, vblank, hsync, vsync, field,
	output reg        vb_level,       // for the main board, not delayed
	output reg        vb_start
);
localparam [9:0] HT = 10'd610, HS = 10'd526, HW = 10'd45;
localparam [8:0] VS = 9'd224;

reg [2:0] p = 0;
reg [9:0] h = 0;
reg [8:0] v = 0;
reg       f = 0;                       // 0: lines 0 2 4.., 1: lines 1 3 5..
reg       sgl = 1, flp = 0;             // starts without interlace
reg [3:0] ha = 0, va = 0;
wire [8:0] vt = sgl ? 9'd262 : f ? 9'd262 : 9'd263;
wire      pend  = p == 3'd4;
wire      hend  = h == HT - 10'd1;
wire      vend  = v == vt - 9'd1;
wire [9:0] hs0 = HS + {{6{ha[3]}},ha};
wire [9:0] hh1 = hs0 + 10'd305;
wire [9:0] hh  = hh1 >= HT ? hh1 - HT : hh1; // half a line after the start of the pulse
wire [8:0] vs0 = VS + {{5{va[3]}},va};
reg       hs = 0, vs = 0;
reg [2:0] vsn;

always @(posedge clk) begin
	p <= pend ? 3'd0 : p + 3'd1;
	vb_start <= 0;
	if(pend) begin
		h <= hend ? 10'd0 : h + 10'd1;
		if(hend) begin
			v <= vend ? 9'd0 : v + 9'd1;
			if(vend) begin sgl <= single; flp <= flip; f <= ~single & ~f; ha <= h_adj; va <= v_adj; end // never inside a pulse
			if(v == 9'd199) begin vb_level <= 1; vb_start <= 1; end
			if(v == vt - 9'd3) vb_level <= 0;
		end
		if(h == hs0) hs <= 1;
		if(h == hs0 + HW) hs <= 0;
		// field with the even lines ends with a pulse half a line later
		if(h == ((~sgl & ~f) ? hh : hs0)) begin
			if(v == vs0 + ((~sgl & ~f & hh < hs0) ? 9'd1 : 9'd0)) begin vs <= 1; vsn <= 0; end
			else if(vs) begin vsn <= vsn + 1'd1; if(vsn == 3'd2) vs <= 0; end
		end
	end
	if(reset) begin vb_level <= 0; end
end

//---------------------------------------------------------------- fetch the next pair of lines
reg [1:0] todo = 0; reg second = 0; reg go = 0; reg [1:0] bank_w = 0;
wire [8:0] vn = vend ? 9'd0 : v + 9'd1;
reg [7:0] ln; reg pp_w = 0;
wire [8:0] lsrc = {ln, second};
always @(posedge clk) begin
	if(pend && h == 10'd2 && vn < 9'd200) begin todo <= 2'd2; second <= 0; ln <= vn[7:0]; pp_w <= vn[0]; end
	else if(todo != 0 && v_req == v_ack && !go) begin go <= 1; v_line <= {1'b0,page,flp ? 9'd399 - lsrc : lsrc}; end
	else if(go) begin go <= 0; v_req <= ~v_req; bank_w <= {pp_w, second}; todo <= todo - 2'd1; second <= 1; end
	if(reset) begin todo <= 0; go <= 0; v_req <= v_ack; end
end
(* ramstyle = "no_rw_check" *) reg [15:0] lb[2048];
always @(posedge clk_ram) if(v_we) lb[{bank_w,v_wa}] <= v_wd;

//---------------------------------------------------------------- dots
// A dot of the board is 5 clocks. Shorter Picture, not on the board, for tubes that hide the ends of a line: dots of 4
// and 5 clocks, spread evenly, so that all 512 take the time of 480, 448 or 432. They stand in the middle of the old
// place; line, sync and everything the game sees stay as they are. In the blanking the dots are those of the board.
reg  [1:0] sh = 0;
always @(posedge clk) if(pend && h == 10'd590 && v == 9'd201) sh <= shorter;   // no picture and no pulse of it here
reg  [9:0] start; reg [5:0] more;                                             // last dot before the picture; 4 clocks and so many 32nds
always @(*) case(sh)
	2'd0: begin start = HT - 10'd1; more = 6'd32; end
	2'd1: begin start = 10'd15; more = 6'd22; end
	2'd2: begin start = 10'd31; more = 6'd12; end
	2'd3: begin start = 10'd39; more = 6'd7;  end
endcase
reg       shown = 0;
reg [8:0] n = 0;
reg [2:0] c = 0;
reg [4:0] part = 0;
wire [5:0] sum  = {1'b0,part} + more;
wire       last = c == (sum[5] ? 3'd4 : 3'd3);
always @(posedge clk) begin
	c <= last ? 3'd0 : c + 3'd1;
	if(shown && last) begin n <= n + 9'd1; part <= sum[4:0]; if(n == 9'd511) shown <= 0; end
	if(pend && h == start) begin shown <= 1; n <= 0; c <= 0; part <= 0; end
end
wire      first = shown ? c == 3'd0 : p == 3'd0;      // first clock of a dot

wire [8:0] xx = flp ? ~n : n;
reg [15:0] lq; reg xl; reg [2:0] c1;
always @(posedge clk) begin lq <= lb[{v[0],c[1:0],xx[8:1]}]; xl <= xx[0]; c1 <= c; end
wire [7:0] lbyte = xl ? lq[7:0] : lq[15:8];

//---------------------------------------------------------------- pixel, 9 clocks after the first clock of its dot
reg [7:0] lo;
reg [23:0] ca, cb;
wire [23:0] c8 = {pal_q[14:10],pal_q[14:12],pal_q[9:5],pal_q[9:7],pal_q[4:0],pal_q[4:2]};
function [7:0] avg(input [7:0] a, b); reg [8:0] s; begin s = {1'b0,a} + {1'b0,b}; avg = s[8:1]; end endfunction
reg [8:0] first_d = 0, hb_d, vb_d, hs_d, vs_d, f_d;
always @(posedge clk) begin
	case(c1)
		3'd0, 3'd2: lo <= lbyte;
		3'd1, 3'd3: pal_a <= lbyte == 0 ? {1'b0,lo} : {1'b1,lbyte};
		default: ;
	endcase
	first_d <= {first_d[7:0],first};
	hb_d <= {hb_d[7:0],~shown}; vb_d <= {vb_d[7:0],v >= 9'd200}; hs_d <= {hs_d[7:0],hs}; vs_d <= {vs_d[7:0],vs}; f_d <= {f_d[7:0],f};
	if(first_d[4]) ca <= c8;           // upper line of the pair
	if(first_d[6]) cb <= c8;           // lower line
	ce_pix <= first_d[8];
	if(first_d[8]) begin
		rgb <= sgl ? {avg(ca[23:16],cb[23:16]),avg(ca[15:8],cb[15:8]),avg(ca[7:0],cb[7:0])} : f ? cb : ca;
		rgb_a <= ca; rgb_b <= cb;
		hblank <= hb_d[8]; vblank <= vb_d[8]; field <= f_d[8];
	end
	hsync <= hs_d[8]; vsync <= vs_d[8];
end
endmodule
