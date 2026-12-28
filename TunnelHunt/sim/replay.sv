module replay(input clk, reset, ce, we0, we1, input [3:0] addr, input [7:0] din, output signed [15:0] audio);
wire [7:0] pot[0:7]; genvar g; generate for (g = 0; g < 8; g = g + 1) begin : p assign pot[g] = 0; end endgenerate
wire [15:0] vol0, vol1;
pokey p0(.clk(clk), .ce(ce), .reset(reset), .addr(addr), .din(din), .we(we0), .dout(), .pot(pot), .vol(vol0));
pokey p1(.clk(clk), .ce(ce), .reset(reset), .addr(addr), .din(din), .we(we1), .dout(), .pot(pot), .vol(vol1));
sound s(.clk(clk), .reset(reset), .pause(1'b0), .vol0(vol0), .vol1(vol1), .audio(audio));
endmodule
