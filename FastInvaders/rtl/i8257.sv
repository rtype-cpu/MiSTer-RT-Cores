// Intel 8257 DMA controller: four channels, fixed or rotating priority, TC stop, autoload of channel 2.
// One byte needs 4 clocks (S1 to S4); the bus is asked for before and given back after each run of bytes.
module i8257
(
	input  logic        clk,
	input  logic        ce,          // CPU clock
	input  logic        rst,
	input  logic  [3:0] a,
	input  logic  [7:0] din,
	input  logic        wr_stb,
	input  logic        rd_stb,
	output logic  [7:0] dout,

	input  logic  [3:0] drq,
	output logic        hrq,
	input  logic        hlda,
	output logic [15:0] addr,
	output logic  [3:0] dack,        // level, S2 to S4
	output logic        xfer,        // one clk, the byte is on the bus
	output logic        tc           // level, with dack
);

logic [15:0] ar[4], cn[4];
logic  [7:0] mode;
logic  [3:0] stat;
logic        fl, upd;
logic  [1:0] ch, rot;
logic  [2:0] s;                      // 0 idle, 1 wait for HLDA, 2-5 = S1-S4

wire [3:0] req = drq & mode[3:0];
logic [1:0] pick;
always_comb begin
	pick = 0;
	if (mode[4]) begin
		for (int i = 3; i >= 0; i--) if (req[2'(rot + i)]) pick = 2'(rot + i);
	end
	else for (int i = 3; i >= 0; i--) if (req[i]) pick = 2'(i);
end

assign addr = ar[ch];
assign tc   = s >= 3 && cn[ch][13:0] == 0;
always_comb begin dack = 0; if (s >= 3) dack[ch] = 1; end
always_comb begin
	dout = {3'b0, upd, stat};
	if (!a[3]) dout = a[0] ? (fl ? cn[a[2:1]][15:8] : cn[a[2:1]][7:0]) : (fl ? ar[a[2:1]][15:8] : ar[a[2:1]][7:0]);
end

always_ff @(posedge clk) begin
	xfer <= 0;
	if (ce) case (s)
		0: if (req != 0) begin hrq <= 1; s <= 1; end
		1: if (hlda) begin
			if (req != 0) begin ch <= pick; s <= 2; end else begin hrq <= 0; s <= 0; end
		end
		2: s <= 3;
		3: s <= 4;
		4: begin s <= 5; xfer <= 1; end
		5: begin
			ar[ch] <= ar[ch] + 16'd1;
			cn[ch][13:0] <= cn[ch][13:0] - 14'd1;
			rot <= ch + 2'd1;
			if (cn[ch][13:0] == 0) begin
				stat[ch] <= 1;
				if (ch == 2 && mode[7]) begin ar[2] <= ar[3]; cn[2] <= cn[3]; end
				else if (mode[6]) mode[ch] <= 0;
			end
			s <= 1;          // S4 looks at the requests for the next byte: see below
		end
		default: s <= 0;
	endcase
	// back to back: state 1 with the bus already granted takes no clock of its own
	if (ce && s == 5) begin
		automatic logic [3:0] rest = req;
		if (cn[ch][13:0] == 0 && mode[6]) rest[ch] = 0;
		if (rest != 0) begin
			s <= 2;
			if (mode[4]) ch <= ch; else for (int i = 3; i >= 0; i--) if (rest[i]) ch <= 2'(i);
		end
		else begin hrq <= 0; s <= 0; end
	end

	if (wr_stb) begin
		if (a[3]) begin mode <= din; fl <= 0; end
		else begin
			fl <= ~fl;
			case ({a[0], fl})
				0: begin ar[a[2:1]][7:0]  <= din; if (a[2:1] == 2 && mode[7]) ar[3][7:0]  <= din; end
				1: begin ar[a[2:1]][15:8] <= din; if (a[2:1] == 2 && mode[7]) ar[3][15:8] <= din; end
				2: begin cn[a[2:1]][7:0]  <= din; if (a[2:1] == 2 && mode[7]) cn[3][7:0]  <= din; end
				3: begin cn[a[2:1]][15:8] <= din; if (a[2:1] == 2 && mode[7]) cn[3][15:8] <= din; end
			endcase
		end
	end
	if (rd_stb) begin if (a[3]) stat <= 0; else fl <= ~fl; end

	if (rst) begin
		mode <= 0; stat <= 0; fl <= 0; upd <= 0; s <= 0; ch <= 0; rot <= 0; hrq <= 0;
		for (int i = 0; i < 4; i++) begin ar[i] <= 0; cn[i] <= 0; end
	end
end
endmodule
