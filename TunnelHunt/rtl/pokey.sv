//============================================================================
//  POKEY (C012294): sound, random numbers, paddle counters
//
//  One step per "ce". Keyboard and serial port are left out, the Tunnel Hunt
//  board has nothing connected to them.
//
//  "pot" is the count at which each paddle line goes high: 0 = always high,
//  228 or more = never. ALLPOT gives 1 for a line that is still low.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pokey
(
	input             clk,
	input             ce,
	input             reset,      // power-on only, the chip has no reset pin

	input       [3:0] addr,
	input       [7:0] din,
	input             we,         // one ce long
	output reg  [7:0] dout,

	input       [7:0] pot[0:7],
	output     [15:0] vol         // volume of the four voices now, voice 1 low
);

reg [7:0] audf[0:3];
reg [7:0] audc[0:3];
reg [7:0] audctl = 0, skctl = 0;

wire run     = (skctl[1:0] != 0);
wire poly9_on = audctl[7];
wire fast1   = audctl[6], fast3 = audctl[5];
wire join12  = audctl[4], join34 = audctl[3];
wire filt1   = audctl[2], filt2 = audctl[1];
wire slow    = audctl[0];
wire twotone = skctl[3];

////////////////////   NOISE   ////////////////////

reg  [3:0] p4 = 0;
reg  [4:0] p5 = 0;
reg  [8:0] p9 = 0;
reg [16:0] p17 = 0;
wire  [3:0] p4_n  = {p4[2:0], ~(p4[2] ^ p4[3])};
wire  [4:0] p5_n  = {p5[3:0], ~(p5[2] ^ p5[4])};
wire  [8:0] p9_n  = {p9[0] ^ p9[5], p9[8:1]};
wire [16:0] p17_n = {p17[0], p17[16:9], p17[8] ^ p17[13], p17[7:1]};

////////////////////   CLOCKS   ////////////////////

reg  [4:0] div28 = 0;
reg  [6:0] div114 = 0;
wire t28   = run && (div28 == 5'd27);
wire t114  = run && (div114 == 7'd113);
wire tbase = slow ? t114 : t28;

////////////////////   VOICES   ////////////////////

// A counter that overflows needs 3 more steps before it reloads (6 for two
// joined ones).
reg [7:0] cnt[0:3];
reg [2:0] bor[0:3];
reg [3:0] out = 0, hp = 0;

reg [3:0] step, fire, load;
reg [2:0] len[0:3];
always_comb begin
	step[0] = run && (fast1 || tbase);
	step[2] = run && (fast3 || tbase);
	step[1] = run && !join12 && tbase;
	step[3] = run && !join34 && tbase;
	len[0]  = fast1 ? (join12 ? 3'd7 : 3'd4) : 3'd1;
	len[2]  = fast3 ? (join34 ? 3'd7 : 3'd4) : 3'd1;
	len[1]  = 3'd1;
	len[3]  = 3'd1;
end

// next state, in the order in which the parts depend on each other
reg [7:0] c[0:3];
reg [2:0] b[0:3];
reg [3:0] o, h;
reg [3:0] np4; reg [4:0] np5; reg [8:0] np9; reg [16:0] np17;

function automatic voice(input old, input [7:0] ctl, input n5, input n4, input nx);
	if (ctl[7] || n5) voice = ctl[5] ? ~old : ctl[6] ? n4 : nx;
	else voice = old;
endfunction

wire wr = ce && we;

genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : v
	assign vol[g*4 +: 4] = ((out[g] ^ hp[g]) | audc[g][4]) ? audc[g][3:0] : 4'd0;
end endgenerate

////////////////////   PADDLES   ////////////////////

reg  [7:0] pot_cnt = 0;
wire       pot_step = run && (t114 || skctl[2]) && (pot_cnt < 8'd228);
wire [7:0] pot_lim = (pot[addr[2:0]] > 8'd228) ? 8'd228 : pot[addr[2:0]];

reg [7:0] allpot;
always_comb for (int i = 0; i < 8; i = i + 1) allpot[i] = (pot[i] != 0) && (pot_cnt <= pot[i]);

always_comb begin
	case (addr)
		4'h8:    dout = allpot;
		4'hA:    dout = poly9_on ? p9[7:0] : p17[15:8];
		4'hB, 4'hC, 4'hD: dout = 8'hFF;
		4'h9:    dout = 8'hFF;
		4'hE, 4'hF: dout = 8'hFF;
		default: dout = (pot_cnt > pot_lim) ? pot_lim : pot_cnt;
	endcase
end

////////////////////   REGISTERS   ////////////////////

always @(posedge clk) begin
	if (ce) begin
		np4 = run ? p4_n : 4'd0; np5 = run ? p5_n : 5'd0;
		np9 = run ? p9_n : 9'h1FF; np17 = run ? p17_n : 17'h1FFFF;
		o = out; h = hp;
		for (int i = 0; i < 4; i = i + 1) begin
			c[i] = cnt[i]; b[i] = bor[i];
			if (step[i]) begin
				c[i] = cnt[i] + 8'd1;
				if (c[i] == 0 && b[i] == 0) b[i] = len[i];
			end
		end
		fire = 0;

		fire[2] = (b[2] == 1);
		if (b[2] != 0) b[2] = b[2] - 3'd1;
		if (fire[2]) begin
			if (join34) begin
				c[3] = c[3] + 8'd1;
				if (c[3] == 0 && b[3] == 0) b[3] = 3'd1;
			end
			else begin c[2] = ~audf[2]; b[2] = 0; end
			o[2] = voice(o[2], audc[2], np5[0], np4[0], poly9_on ? np9[0] : np17[0]);
			h[0] = filt1 ? o[0] : 1'b1;
		end

		fire[3] = (b[3] == 1);
		if (b[3] != 0) b[3] = b[3] - 3'd1;
		if (fire[3]) begin
			if (join34) begin c[2] = ~audf[2]; b[2] = 0; end
			c[3] = ~audf[3]; b[3] = 0;
			o[3] = voice(o[3], audc[3], np5[0], np4[0], poly9_on ? np9[0] : np17[0]);
			h[1] = filt2 ? o[1] : 1'b1;
		end

		if (twotone && b[1] == 1) begin c[0] = ~audf[0]; b[0] = 0; end

		fire[0] = (b[0] == 1);
		if (b[0] != 0) b[0] = b[0] - 3'd1;
		if (fire[0]) begin
			if (join12) begin
				c[1] = c[1] + 8'd1;
				if (c[1] == 0 && b[1] == 0) b[1] = 3'd1;
			end
			else begin c[0] = ~audf[0]; b[0] = 0; end
			o[0] = voice(o[0], audc[0], np5[0], np4[0], poly9_on ? np9[0] : np17[0]);
		end

		fire[1] = (b[1] == 1);
		if (b[1] != 0) b[1] = b[1] - 3'd1;
		if (fire[1]) begin
			if (join12) begin c[0] = ~audf[0]; b[0] = 0; end
			c[1] = ~audf[1]; b[1] = 0;
			o[1] = voice(o[1], audc[1], np5[0], np4[0], poly9_on ? np9[0] : np17[0]);
		end

		p4 <= np4; p5 <= np5; p9 <= np9; p17 <= np17;
		div28  <= (!run || t28)  ? 5'd0 : div28 + 5'd1;
		div114 <= (!run || t114) ? 7'd0 : div114 + 7'd1;
		for (int i = 0; i < 4; i = i + 1) begin cnt[i] <= c[i]; bor[i] <= b[i]; end
		out <= o; hp <= h;
		if (pot_step) pot_cnt <= pot_cnt + 8'd1;
	end
	if (wr) case (addr)
		4'h0, 4'h2, 4'h4, 4'h6: audf[addr[2:1]] <= din;
		4'h1, 4'h3, 4'h5, 4'h7: audc[addr[2:1]] <= din;
		4'h8: audctl <= din;
		4'h9: begin
			for (int i = 0; i < 4; i = i + 1) begin cnt[i] <= ~audf[i]; bor[i] <= 0; end
			out <= 0; hp <= 4'b0011;
		end
		4'hB: if (run) pot_cnt <= 0;
		4'hF: begin
			skctl <= din;
			if (din[1:0] == 0) begin
				p4 <= 0; p5 <= 0; p9 <= 9'h1FF; p17 <= 17'h1FFFF; div28 <= 0; div114 <= 0;
			end
		end
		default: ;
	endcase
	if (reset) begin
		skctl <= 0; audctl <= 0; pot_cnt <= 0; out <= 0; hp <= 0; div28 <= 0; div114 <= 0;
		for (int i = 0; i < 4; i = i + 1) begin audf[i] <= 0; audc[i] <= 8'hB0; cnt[i] <= 0; bor[i] <= 0; end
	end
end

endmodule
