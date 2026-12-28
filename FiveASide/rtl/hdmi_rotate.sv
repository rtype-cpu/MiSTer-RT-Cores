// Upright HDMI picture: 400 x 512 from both lines of each pair, written to three buffers in DDR3
module hdmi_rotate(
	input             clk,
	input             ce,
	input      [23:0] rgb_a, rgb_b,   // upper and lower line
	input             hblank, vblank,
	input             enable,

	output            FB_EN,
	output      [4:0] FB_FORMAT,
	output     [11:0] FB_WIDTH, FB_HEIGHT,
	output     [31:0] FB_BASE,
	output     [13:0] FB_STRIDE,
	input             FB_VBL, FB_LL,

	output            DDRAM_CLK,
	input             DDRAM_BUSY,
	output      [7:0] DDRAM_BURSTCNT,
	output     [28:0] DDRAM_ADDR,
	output     [63:0] DDRAM_DIN,
	output      [7:0] DDRAM_BE,
	output            DDRAM_WE,
	output            DDRAM_RD
);
localparam [6:0] MEM = 7'b0010010;
assign FB_EN = en[1]; assign FB_FORMAT = 5'b00110; assign FB_WIDTH = 12'd400; assign FB_HEIGHT = 12'd512;
assign FB_BASE = {MEM,o_fb,23'd0}; assign FB_STRIDE = 14'd2048;
assign DDRAM_CLK = clk; assign DDRAM_BURSTCNT = 8'd1; assign DDRAM_BE = 8'hff; assign DDRAM_RD = 1'b0;
reg [1:0] en = 0, i_fb = 0, o_fb = 0; reg ready = 0;
reg [8:0] x; reg [7:0] y; reg hb_o, vb_o, vs_o;
reg [16:0] a; reg [63:0] d; reg we = 0;
assign DDRAM_ADDR = {MEM,i_w,3'd0,a}; assign DDRAM_DIN = d; assign DDRAM_WE = we;
reg [1:0] i_w;
function [1:0] other(input [1:0] a, b); other = (a != 2'd0 && b != 2'd0) ? 2'd0 : (a != 2'd1 && b != 2'd1) ? 2'd1 : 2'd2; endfunction
always @(posedge clk) begin
	vs_o <= FB_VBL;
	if(we && !DDRAM_BUSY) we <= 0;
	if(ce) begin
		hb_o <= hblank; vb_o <= vblank;
		if(!hblank && !vblank) begin
			// first line at the right edge, going down; the upper line of a pair is right of the lower one
			we <= enable; i_w <= i_fb; a <= {x,8'd199 - y}; d <= {8'd0,rgb_a[7:0],rgb_a[15:8],rgb_a[23:16],8'd0,rgb_b[7:0],rgb_b[15:8],rgb_b[23:16]};
			x <= x + 1'd1;
		end
		if(hblank && !hb_o) begin x <= 0; if(!vblank) y <= y + 1'd1; end
		if(vblank) y <= 0;
		if(vblank && !vb_o) begin
			en <= {en[0] & enable,enable};
			if(FB_LL) i_fb <= {1'b0,~i_fb[0]}; else begin i_fb <= other(i_fb,o_fb); done <= i_fb; ready <= 1; end
		end
	end
	if(FB_VBL && !vs_o) begin if(FB_LL) o_fb <= {1'b0,~i_fb[0]}; else if(ready) begin o_fb <= done; ready <= ce && vblank && !vb_o; end end
end
reg [1:0] done = 0;
endmodule
