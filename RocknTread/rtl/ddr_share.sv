// The DDR3 port, shared by the sample reader and the framework's HDMI
// rotation. The rotation writes one dot at a time and does not wait, so its
// writes queue here; the sample reads go first.
module ddr_share #(
	parameter logic [31:0] SAMPLES = 32'h3000_0000
) (
	input  logic         clk,
	input  logic         reset,

	input  logic         snd_req,
	input  logic [26:3]  snd_ra,
	input  logic [4:0]   snd_blocks,     // 4 MB blocks present, the rest reads FF
	output logic         snd_ok,
	output logic [63:0]  snd_rd,

	input  logic [28:0]  r_addr,
	input  logic [63:0]  r_din,
	input  logic [7:0]   r_be,
	input  logic         r_we,

	input  logic         DDRAM_BUSY,
	output logic [7:0]   DDRAM_BURSTCNT,
	output logic [28:0]  DDRAM_ADDR,
	input  logic [63:0]  DDRAM_DOUT,
	input  logic         DDRAM_DOUT_READY,
	output logic         DDRAM_RD,
	output logic [63:0]  DDRAM_DIN,
	output logic [7:0]   DDRAM_BE,
	output logic         DDRAM_WE
);
	// queue: address, 32 bits of picture, which half
	(* ramstyle = "no_rw_check" *) logic [61:0] q [0:255];
	logic [8:0] wp, rp; logic [61:0] h; logic hv;
	wire  taken = DDRAM_WE && !DDRAM_BUSY;
	wire  empty = wp == rp;
	always_ff @(posedge clk) begin
		if (r_we) q[wp[7:0]] <= {r_be[4], r_addr, r_din[31:0]};
		h <= q[rp[7:0]];
	end
	logic hr;                                  // h was read this clock
	always_ff @(posedge clk) begin
		if (reset) begin wp <= 0; rp <= 0; hv <= 0; hr <= 0; end
		else begin
			if (r_we && (wp - rp) != 9'd256) wp <= wp + 9'd1;
			hr <= !empty && !hv && !hr;
			if (hr) hv <= 1;
			if (taken) begin hv <= 0; rp <= rp + 9'd1; end
		end
	end

	typedef enum logic [1:0] {IDLE, ASK, WAIT, WR} st_t; st_t st;
	always_ff @(posedge clk) begin
		snd_ok <= 0;
		if (reset) st <= IDLE;
		else case (st)
			IDLE: if (snd_req && !snd_ok) begin
					if (snd_ra[26:22] >= snd_blocks) begin snd_ok <= 1; snd_rd <= '1; end
					else st <= ASK;
				end else if (hv) st <= WR;
			ASK:  if (!DDRAM_BUSY) st <= WAIT;
			WAIT: if (DDRAM_DOUT_READY) begin snd_rd <= DDRAM_DOUT; snd_ok <= 1; st <= IDLE; end
			WR:   if (!DDRAM_BUSY) st <= IDLE;
		endcase
	end
	assign DDRAM_RD       = st == ASK;
	assign DDRAM_WE       = st == WR;
	assign DDRAM_BURSTCNT = 8'd1;
	assign DDRAM_ADDR     = (st == WR) ? h[60:32] : SAMPLES[31:3] + {5'd0, snd_ra};
	assign DDRAM_DIN      = {2{h[31:0]}};
	assign DDRAM_BE       = (st == WR) ? (h[61] ? 8'hf0 : 8'h0f) : 8'hff;
endmodule
