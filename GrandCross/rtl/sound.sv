// Sound: OKI M6295 (effects) and the ES-8712, which plays 4-bit samples from
// its own ROM through an OKI M6585 (music, speech).
module sound #(
	parameter bit AS_MAME = 0          // simulation: clk is 48 MHz
) (
	input  logic        clk,            // 50.11 MHz
	input  logic        reset,
	input  logic        pause,

	// writes from the 68000, one clock each
	input  logic        oki_we, es_we, es_rst,
	input  logic [2:0]  es_a,
	input  logic [7:0]  din,
	output logic [7:0]  oki_q,
	output logic        es_irq,
	input  logic        oki_bank, es_bank,

	// samples, 8 bytes at a time. bit 18 = 0: ES-8712 (2 MB), 1: M6295 (512 KB)
	output logic        rom_req,
	output logic [18:0] rom_addr,
	input  logic        rom_ok,
	input  logic [63:0] rom_data,

	output logic signed [15:0] out,
	output logic        dbg_vck
);
	// 1.056 MHz and 640 kHz resonators out of 50.113636 MHz
	localparam int OD = AS_MAME ? 500 : 91875, ON = AS_MAME ? 11 : 1936, MD = AS_MAME ? 75 : 55125, MN = AS_MAME ? 1 : 704;
	logic [16:0] ao, am; logic cen_o, cen_m;
	always_ff @(posedge clk) begin
		cen_o <= 0; cen_m <= 0;
		if (!pause) begin
			if (ao >= 17'(OD - ON)) begin ao <= ao - (17'(OD - ON)); cen_o <= 1; end else ao <= ao + 17'(ON);
			if (am >= 17'(MD - MN))  begin am <= am - (17'(MD - MN));  cen_m <= 1; end else am <= am + 17'(MN);
		end
		if (reset) begin ao <= 0; am <= 0; end
	end

	// ------------------------------------------------------------- M6295
	logic [17:0] oa; logic [7:0] od; logic o_hit; logic signed [13:0] o_snd;
	jt6295 #(.INTERPOL(0)) u_oki (.rst(reset), .clk, .cen(cen_o), .ss(1'b1), .wrn(~oki_we), .din, .dout(oki_q),
		.rom_addr(oa), .rom_data(od), .rom_ok(o_hit), .sound(o_snd), .sample());

	// ------------------------------------------------------------- ES-8712
	// The first and the last address, then "go". When the end is reached the
	// chip raises the interrupt; the 68000 then resets it and sends the next piece.
	logic [19:0] first, last, pos;
	logic        playing, low;          // low: the byte's second half comes next
	logic [5:0]  vck;                   // 640 kHz / 40 = 16 kHz
	logic [63:0] e_line; logic [17:0] e_tag; logic e_val;
	wire  [17:0] e_want = {es_bank, pos[19:3]};
	wire         e_hit = e_val && e_tag == e_want;
	wire  [7:0]  e_byte = e_line[{pos[2:0], 3'b000} +: 8];
	wire  [3:0]  nib = low ? e_byte[3:0] : e_byte[7:4];
	wire         tick = cen_m && vck == 6'd39;
	assign dbg_vck = tick;

	logic signed [12:0] sig; logic [5:0] step;
	logic [10:0] size; logic signed [13:0] nxt; logic [12:0] mag;
	always_comb begin
		mag = 13'(size >> 3) + (nib[0] ? 13'(size >> 2) : 13'd0) + (nib[1] ? 13'(size >> 1) : 13'd0) + (nib[2] ? 13'(size) : 13'd0);
		nxt = nib[3] ? 14'(sig) - $signed({1'b0, mag}) : 14'(sig) + $signed({1'b0, mag});
	end
	always_ff @(posedge clk) begin
		if (cen_m) vck <= tick ? 6'd0 : vck + 6'd1;
		if (tick) begin
			if (!playing || pos > last) begin
				sig <= 0; step <= 0; low <= 0;
				if (playing) begin playing <= 0; es_irq <= 1; end
			end else begin
				sig  <= nxt > 14'sd2047 ? 13'sd2047 : nxt < -14'sd2048 ? -13'sd2048 : nxt[12:0];
				if (!nib[2]) step <= step == 0 ? 6'd0 : step - 6'd1;
				else step <= (step + {4'd0, nib[1:0], 1'b0} + 7'd2 > 7'd48) ? 6'd48 : step + {3'd0, nib[1:0], 1'b0} + 6'd2;
				low <= ~low;
				if (low) begin if (pos == 20'hfffff) begin playing <= 0; es_irq <= 1; low <= 0; end pos <= pos + 20'd1; end
			end
		end
		if (es_we) case (es_a)
			3'd0: first[7:0]   <= din;
			3'd1: first[15:8]  <= din;
			3'd2: first[19:16] <= din[3:0];
			3'd3: last[7:0]    <= din;
			3'd4: last[15:8]   <= din;
			3'd5: last[19:16]  <= din[3:0];
			3'd6: if (first < last) begin
					if (!playing) begin playing <= 1; es_irq <= 0; pos <= first; end
				end else if (playing) begin playing <= 0; es_irq <= 1; end
			default: ;
		endcase
		if (es_rst || reset) begin playing <= 0; es_irq <= 0; end
		if (reset) begin vck <= 0; sig <= 0; step <= 0; low <= 0; first <= 0; last <= 0; pos <= 0; end
	end
	// 16 * 1.1^step
	always_comb case (step)
		6'd0: size = 16;    6'd1: size = 17;    6'd2: size = 19;    6'd3: size = 21;    6'd4: size = 23;
		6'd5: size = 25;    6'd6: size = 28;    6'd7: size = 31;    6'd8: size = 34;    6'd9: size = 37;
		6'd10: size = 41;   6'd11: size = 45;   6'd12: size = 50;   6'd13: size = 55;   6'd14: size = 60;
		6'd15: size = 66;   6'd16: size = 73;   6'd17: size = 80;   6'd18: size = 88;   6'd19: size = 97;
		6'd20: size = 107;  6'd21: size = 118;  6'd22: size = 130;  6'd23: size = 143;  6'd24: size = 157;
		6'd25: size = 173;  6'd26: size = 190;  6'd27: size = 209;  6'd28: size = 230;  6'd29: size = 253;
		6'd30: size = 279;  6'd31: size = 307;  6'd32: size = 337;  6'd33: size = 371;  6'd34: size = 408;
		6'd35: size = 449;  6'd36: size = 494;  6'd37: size = 544;  6'd38: size = 598;  6'd39: size = 658;
		6'd40: size = 724;  6'd41: size = 796;  6'd42: size = 876;  6'd43: size = 963;  6'd44: size = 1060;
		6'd45: size = 1166; 6'd46: size = 1282; 6'd47: size = 1411; default: size = 1552;
	endcase

	// ------------------------------------------------------------- sample ROMs
	logic [63:0] o_line; logic [15:0] o_tag; logic o_val, who;
	wire  [15:0] o_want = {oki_bank, oa[17:3]};
	assign o_hit = o_val && o_tag == o_want;
	assign od    = o_line[{oa[2:0], 3'b000} +: 8];
	always_ff @(posedge clk) begin
		if (reset) begin rom_req <= 0; o_val <= 0; e_val <= 0; end
		else if (rom_req) begin
			if (rom_ok) begin
				rom_req <= 0;
				if (who) begin o_line <= rom_data; o_val <= 1; end else begin e_line <= rom_data; e_val <= 1; end
			end
		end else if (!rom_ok) begin
			if (playing && !e_hit)  begin rom_req <= 1; who <= 0; e_tag <= e_want; e_val <= 0; rom_addr <= {1'b0, e_want}; end
			else if (!o_hit)        begin rom_req <= 1; who <= 1; o_tag <= o_want; o_val <= 0; rom_addr <= {3'b100, o_want}; end
		end
	end

	// ------------------------------------------------------------- mix
	// MAME's levels: M6295 0.30, M6585 1.00 with its full swing at half scale
	logic signed [21:0] mo; logic signed [17:0] sum;
	always_ff @(posedge clk) begin
		mo  <= o_snd * 8'sd77;                               // one voice's 2048 -> 0.30 * 32768
		sum <= 18'(mo >>> 4) + 18'(sig) * 18'sd8;
		out <= sum > 18'sd32767 ? 16'sh7fff : sum < -18'sd32768 ? 16'sh8000 : sum[15:0];
	end
endmodule
