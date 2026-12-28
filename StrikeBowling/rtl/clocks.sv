//============================================================================
//  Strike Bowling clocks
//
//  The board has one 19.968 MHz crystal. clk is twice that, 39.936 MHz:
//  pixel clock / 8 (4.992 MHz), 8080 / 20 (1.9968 MHz), AY-3-8910 / 32
//  (1.248 MHz).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module clocks
(
	input      clk,
	input      pause,
	output reg ce_pix,
	output reg cpu_f1,
	output reg cpu_f2,
	output reg ce_ay
);

reg [2:0] pix = 0;
reg [4:0] cpu = 0;
reg [4:0] ay  = 0;
always @(posedge clk) begin
	pix    <= pix + 1'd1;
	ce_pix <= (pix == 0);
	cpu_f1 <= 0;
	cpu_f2 <= 0;
	ce_ay  <= 0;
	if (!pause) begin
		cpu    <= (cpu == 5'd19) ? 5'd0 : cpu + 1'd1;
		cpu_f1 <= (cpu == 5'd0);
		cpu_f2 <= (cpu == 5'd8);
		ay     <= ay + 1'd1;
		ce_ay  <= (ay == 0);
	end
end

endmodule
