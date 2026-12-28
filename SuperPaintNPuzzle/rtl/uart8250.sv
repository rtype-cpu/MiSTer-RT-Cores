//
// 8250 serial port. The bytes go to and come from the touch panel whole, each after the time that its bits take
// (one start bit, eight data bits, one stop bit).
//
module uart8250
(
	input            clk,
	input            ce,
	input            reset,
	input            tick,        // 1.8432 MHz
	input            sel,         // one clock for each access
	input            we,
	input      [2:0] a,
	input      [7:0] din,
	output reg [7:0] dout,
	output           irq,

	output reg       tx_v,        // a byte has left
	output reg [7:0] tx_d,
	input            rx_v,        // a byte has come in
	input      [7:0] rx_d
);
reg [15:0] div = 0;
reg  [7:0] lcr = 0, scr = 0, thr, tsr, rbr = 0;
reg  [4:0] mcr = 0;
reg  [3:0] ier = 0;
reg        dr = 0, oe = 0, thre = 1, temt = 1, thr_int = 0;
reg [15:0] bcnt;
reg  [7:0] sub;                   // 160 clocks of 16 times the bit rate
wire       dlab = lcr[7];

wire i_line = ier[2] & oe;
wire i_rx   = ier[0] & dr;
wire i_tx   = ier[1] & thr_int;
assign irq  = i_line | i_rx | i_tx;
wire [7:0] iir = i_line ? 8'h06 : i_rx ? 8'h04 : i_tx ? 8'h02 : 8'h01;

always @* case (a)
	0: dout = dlab ? div[7:0]  : rbr;
	1: dout = dlab ? div[15:8] : {4'd0, ier};
	2: dout = iir;
	3: dout = lcr;
	4: dout = {3'd0, mcr};
	5: dout = {1'b0, temt & thre, thre, 3'd0, oe, dr};
	6: dout = 8'h00;
	7: dout = scr;
endcase

always @(posedge clk) if (ce) begin
	tx_v <= 0;
	if (tick && ~temt) begin
		if (bcnt == 0) begin
			bcnt <= div - 1'd1;
			sub  <= sub - 1'd1;
			if (sub == 0) begin tx_v <= 1; tx_d <= tsr; temt <= 1; end
		end
		else bcnt <= bcnt - 1'd1;
	end
	if (temt & ~thre) begin tsr <= thr; temt <= 0; thre <= 1; thr_int <= 1; bcnt <= div - 1'd1; sub <= 8'd159; end
	if (rx_v) begin rbr <= rx_d; dr <= 1; if (dr) oe <= 1; end

	if (sel & ~we) case (a)
		0: if (~dlab & ~rx_v) dr <= 0;
		2: if (iir == 8'h02) thr_int <= 0;
		5: oe <= 0;
		default: ;
	endcase
	if (sel & we) case (a)
		0: if (dlab) div[7:0] <= din; else begin thr <= din; thre <= 0; thr_int <= 0; end
		1: if (dlab) div[15:8] <= din; else begin ier <= din[3:0]; if (din[1] & ~ier[1] & thre) thr_int <= 1; end
		3: lcr <= din;
		4: mcr <= din[4:0];
		7: scr <= din;
		default: ;
	endcase
	if (reset) begin ier <= 0; lcr <= 0; mcr <= 0; dr <= 0; oe <= 0; thre <= 1; temt <= 1; thr_int <= 0; tx_v <= 0; end
end
endmodule
