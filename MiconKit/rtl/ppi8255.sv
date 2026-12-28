//============================================================================
//  8255 programmable peripheral interface, the parts the Micon-Kit board uses:
//    mode 0 on all ports, mode 1 input on port A (PC4 = STB, PC5 = IBF, PC3 = INTR)
//  The games write mode B8: port A strobed input, port B output,
//  port C bits 6-7 input, port C bits 0-2 output.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module ppi8255
(
	input            clk,
	input            reset,

	input      [1:0] a,
	input      [7:0] din,
	output reg [7:0] dout,
	input            wr,       // one clock
	input            rd_end,   // one clock at the end of a read

	input      [7:0] pa_i,
	output     [7:0] pb_o,     // 0 while port B is an input
	input      [7:0] pc_i,
	output     [7:0] pc_o      // output latch; pins that are inputs read 0
);

reg [6:0] mode;
reg [7:0] pa_l, pb_l, pc_l;    // output latches
reg [7:0] pa_in;               // mode 1 input latch
reg       ibf, inte;
`ifdef SIM_MAME_LATCH
reg       stb_d;
`endif

wire a_mode1 = mode[5] & ~mode[6] & mode[4];
wire stb     = a_mode1 & ~pc_i[4];
wire intr    = ibf & inte & ~stb;

assign pb_o = mode[1] ? 8'h00 : pb_l;
assign pc_o = {mode[3] ? 4'h0 : pc_l[7:4], mode[0] ? 4'h0 : pc_l[3:0]};

always @(posedge clk) begin
	if(reset) begin
		mode <= 7'h1B;
		{pa_l, pb_l, pc_l, pa_in} <= 0;
		{ibf, inte} <= 0;
	end
	else begin
		// The latch follows the port while STB is low and holds it afterwards.
`ifdef SIM_MAME_LATCH            // simulation only: MAME loads once and clears the latch on a read
		stb_d <= stb;
		if(stb & ~stb_d) begin
			pa_in <= pa_i;
			ibf   <= 1;
		end
		else if(rd_end && a == 0) pa_in <= 0;
		if(0) begin end
`else
		if(stb) begin
			pa_in <= pa_i;
			ibf   <= 1;
		end
`endif
		else if(rd_end && a == 0) ibf <= 0;

		if(wr) case(a)
			0: pa_l <= din;
			1: pb_l <= din;
			2: pc_l <= din;
			3: if(din[7]) begin
					mode <= din[6:0];
					{pa_l, pb_l, pc_l} <= 0;
					{ibf, inte} <= 0;
				end
				else begin
					pc_l[din[3:1]] <= din[0];
					if(a_mode1 && din[3:1] == 4) inte <= din[0];
				end
		endcase
	end
end

always @(*) begin
	case(a)
		0: dout = a_mode1 ? pa_in : mode[4] ? pa_i : pa_l;
		1: dout = mode[1] ? 8'hFF : pb_l;
		2: begin
				dout[7:4] = mode[3] ? pc_i[7:4] : pc_l[7:4];
				dout[3:0] = mode[0] ? pc_i[3:0] : pc_l[3:0];
				if(a_mode1) dout[5:3] = {ibf, inte, intr};
			end
		default: dout = 8'hFF;
	endcase
end

endmodule
