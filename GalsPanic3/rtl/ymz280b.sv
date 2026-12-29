//============================================================================
//  Yamaha YMZ280B: 8 voices of ADPCM or PCM from ROM
//
//  Rules of MAME's ymz280b.cpp: 2 x clock / 384 output samples per second,
//  straight lines between the samples of a voice, volume 0-255 and pan.
//  Left and right are added: the board is taken to be mono, like MAME does.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ymz280b
(
	input             clk,
	input             reset,
	input             tick,          // one clock, 86.8 kHz

	input             wr,            // one clock
	input             a0,
	input       [7:0] din,
	input             rd,            // one clock, status is cleared after it
	output      [7:0] dout,

	output reg        rom_req = 0,
	output reg [23:0] rom_addr,      // byte
	input             rom_ack,
	input             rom_valid,
	input       [7:0] rom_data,

	output reg signed [15:0] snd = 0,
	output reg        late
);

localparam [4:0] V_IDLE = 0, V_BEGIN = 1, V_NEW = 2, V_NEW2 = 3, V_BYTE = 4, V_BYTE2 = 5, V_ADPCM = 6, V_ADPCM2 = 7, V_ADPCM3 = 8, V_END = 9, V_STORE = 10, V_MIX = 11, V_MIX2 = 12, V_MIX3 = 13, V_MIX4 = 14, V_NEXT = 15, V_EXT = 16, V_EXT2 = 17, V_BYTEB = 18, V_BYTEB2 = 19, V_LOOP = 20, V_LOAD = 21;
reg   [4:0] st = V_IDLE;
reg         hurry = 0;                // a tick came while the 68000's byte was read

// ======== registers ========
reg  [7:0] adr;
reg  [8:0] fnum[0:7];
reg  [1:0] mode[0:7];
reg  [7:0] level[0:7];
reg  [3:0] pan[0:7];
reg  [7:0] loop, keyon, playing, ended;
reg  [7:0] restart;                  // key on: begins at the next step of the voice
reg [23:0] a_start[0:7], a_ls[0:7], a_le[0:7], a_stop[0:7];
reg        key_en, ext_en, irq_en;
reg  [7:0] irq_mask, status;
reg [23:0] ext_a;
reg  [7:0] ext_q;
reg        ext_go;                   // read a byte for the 68000
assign dout = a0 ? status : ext_en ? ext_q : 8'hFF;

wire [2:0] wv = adr[4:2];
reg  [2:0] v;                        // voice being worked on
reg        set_end;                  // it has reached its last sample

always @(posedge clk) begin
	ext_go <= 0;
	if (st == V_NEW2) restart[v] <= 0;
	if (wr & ~a0) adr <= din;
	if (wr & a0) begin
		if (~adr[7]) case ({adr[6:5], adr[1:0]})
			4'h0: fnum[wv][7:0] <= din;
			4'h1: begin
				fnum[wv][8] <= din[0]; loop[wv] <= din[4];
				if (din[6:5] != 0) mode[wv] <= din[6:5];
				keyon[wv] <= din[7] && din[6:5] != 0;
				if (!keyon[wv] && din[7] && din[6:5] != 0 && key_en) begin playing[wv] <= 1; ended[wv] <= 0; restart[wv] <= 1; end
				else if (keyon[wv] && !(din[7] && din[6:5] != 0)) begin playing[wv] <= 0; ended[wv] <= 0; end
			end
			4'h2: level[wv] <= din;
			4'h3: pan[wv] <= din[3:0];
			4'h4: a_start[wv][23:16] <= din;
			4'h5: a_ls[wv][23:16] <= din;
			4'h6: a_le[wv][23:16] <= din;
			4'h7: a_stop[wv][23:16] <= din;
			4'h8: a_start[wv][15:8] <= din;
			4'h9: a_ls[wv][15:8] <= din;
			4'hA: a_le[wv][15:8] <= din;
			4'hB: a_stop[wv][15:8] <= din;
			4'hC: a_start[wv][7:0] <= din;
			4'hD: a_ls[wv][7:0] <= din;
			4'hE: a_le[wv][7:0] <= din;
			4'hF: a_stop[wv][7:0] <= din;
		endcase
		else case (adr)
			8'h84: ext_a[23:16] <= din;
			8'h85: ext_a[15:8] <= din;
			8'h86: begin ext_a[7:0] <= din; ext_go <= ext_en; end
			8'hFE: irq_mask <= din;
			8'hFF: begin
				key_en <= din[7]; ext_en <= din[6]; irq_en <= din[4];
				if (key_en & ~din[7]) begin playing <= 0; ended <= 0; end
				if (~key_en & din[7]) playing <= playing | (keyon & loop);
			end
			default: ;
		endcase
	end
	if (rd & a0) status <= 0;
	if (rd & ~a0 & ext_en) begin ext_a <= ext_a + 1'd1; ext_go <= 1; end
	if (set_end) begin
		if (playing[v]) ended[v] <= 1;
		playing[v] <= 0; status[v] <= 1;
	end
	if (reset) begin
		adr <= 0; keyon <= 0; playing <= 0; ended <= 0; restart <= 0; loop <= 0; status <= 0; key_en <= 0; ext_en <= 0; irq_en <= 0; irq_mask <= 0;
		for (int i = 0; i < 8; i++) begin fnum[i] <= 0; mode[i] <= 0; level[i] <= 0; pan[i] <= 0; end
	end
end

// ======== state of the voices ========
reg         [24:0] pos[0:7];         // half bytes
reg signed  [15:0] sig[0:7], lsig[0:7], prev[0:7], curr[0:7];
reg         [14:0] stp[0:7], lstp[0:7];
reg          [7:0] looped;
reg          [9:0] frac[0:7];

reg         ext_wait = 0;

reg        [24:0] p;
reg signed [15:0] s, ls, pr, cu;
reg        [14:0] q, lq;
reg         [9:0] f;
reg signed [15:0] made;              // the new sample
reg         [7:0] byt;
reg         [1:0] md;
reg               lp;
reg        [23:0] le, ls_a, stopa;

wire        [3:0] nib = p[0] ? byt[3:0] : byt[7:4];
// (step * (2 n + 1)) / 8, rounded to zero
reg        [19:0] mag;
wire signed [17:0] sum = nib[3] ? s - $signed({1'b0, mag[19:3]}) : s + $signed({1'b0, mag[19:3]});
wire signed [15:0] sum_c = sum > 32767 ? 16'sd32767 : sum < -32768 ? -16'sd32768 : sum[15:0];
reg         [9:0] scale;
always @* case (nib[2:0])
	3'd4: scale = 10'h133; 3'd5: scale = 10'h199; 3'd6: scale = 10'h200; 3'd7: scale = 10'h266; default: scale = 10'h0E6;
endcase
reg        [24:0] q_n;
wire       [16:0] q_s = q_n[24:8];

// slowly to zero after the end of a sample
wire signed [15:0] neg = -cu;
wire       [19:0] fade_p = {4'd0, cu} * 5'd15, fade_n = {4'd0, neg} * 5'd15;
wire signed [15:0] fade = cu == 0 ? 16'sd0 : cu[15] ? -$signed(fade_n[19:4]) : $signed(fade_p[19:4]);

// volume of both sides together
reg         [8:0] vol;
function [8:0] both(input [7:0] l, input [3:0] a);
	reg [2:0] k; reg [10:0] m; reg [21:0] t;
	begin
		// louder side full, the other l * k / 7
		k = a == 8 ? 3'd7 : a == 0 ? 3'd0 : a < 8 ? a[2:0] - 3'd1 : 3'd7 - a[2:0];
		m = l * k;
		t = m * 11'd1171;            // / 7 (exact up to 1785)
		both = {1'b0, l} + t[20:13];
	end
endfunction

reg signed [26:0] acc;
reg signed [25:0] part;
reg signed [27:0] mixp, mixc;
wire signed [16:0] inter = (mixp + mixc) >>> 9;
reg signed [16:0] inter_r;

always @(posedge clk) begin
	set_end <= 0; late <= 0;
	if (ext_go) ext_wait <= 1;
	if (rom_ack) rom_req <= 0;

	case (st)
	V_IDLE: if (ext_wait) begin rom_req <= 1; rom_addr <= ext_a; ext_wait <= 0; st <= V_EXT; end
	V_EXT: if (rom_valid) begin ext_q <= rom_data; st <= V_IDLE; end

	V_BEGIN: begin
		p <= pos[v]; s <= sig[v]; q <= stp[v]; ls <= lsig[v]; lq <= lstp[v]; pr <= prev[v]; cu <= curr[v]; f <= frac[v];
		md <= mode[v]; lp <= loop[v]; le <= a_le[v]; ls_a <= a_ls[v]; stopa <= a_stop[v];
		vol <= both(level[v], pan[v]);
		st <= V_NEW;
	end
	V_NEW: begin
		// a silent voice begins at once
		if (!playing[v] && cu == 0 && pr == 0) begin f <= 10'd512; inter_r <= 0; st <= V_NEXT; end
		else if (f[9]) st <= V_NEW2;
		else st <= V_MIX;
	end
	V_NEW2: begin
		f <= {1'b0, f[8:0]}; pr <= cu; made <= 0;
		if (restart[v]) begin p <= {a_start[v], 1'b0}; s <= 0; q <= 15'h7F; ls <= 0; lq <= 15'h7F; looped[v] <= 0; end
		if (playing[v]) st <= V_BYTE;
		else begin made <= ended[v] ? fade : 16'sd0; st <= V_STORE; end
	end
	V_BYTE: begin rom_req <= 1; rom_addr <= p[24:1]; st <= V_BYTE2; end
	V_BYTE2: if (rom_valid) begin
		byt <= rom_data;
		st <= md == 1 ? V_ADPCM : md == 2 ? V_END : V_BYTEB;
		made <= {rom_data, 8'd0};
	end
	// 16 bit samples: low byte first
	V_BYTEB: begin rom_req <= 1; rom_addr <= p[24:1] + 1'd1; st <= V_BYTEB2; end
	V_BYTEB2: if (rom_valid) begin made <= {rom_data, byt}; st <= V_END; end

	V_ADPCM: begin mag <= q * {1'b0, nib[2:0], 1'b1}; q_n <= q * scale; st <= V_ADPCM2; end
	V_ADPCM2: begin
		s <= sum_c; made <= sum_c;
		q <= q_s > 17'h6000 ? 15'h6000 : q_s < 17'h7F ? 15'h7F : q_s[14:0];
		st <= V_END;
	end
	V_END: begin p <= p + (md == 1 ? 25'd1 : md == 2 ? 25'd2 : 25'd4); st <= V_LOOP; end
	V_LOOP: begin
		st <= V_STORE;
		if (lp) begin
			if (md == 1 && p == {ls_a, 1'b0} && !looped[v]) begin ls <= s; lq <= q; end
			if (p >= {le, 1'b0} && keyon[v]) begin
				p <= {ls_a, 1'b0};
				if (md == 1) begin
					looped[v] <= 1;
					// the loop can begin where it ends
					if (!(p == {ls_a, 1'b0} && !looped[v])) begin s <= ls; q <= lq; end
				end
				if (ls_a >= stopa) set_end <= 1;
			end
			else if (p >= {stopa, 1'b0}) set_end <= 1;
		end
		else if (p >= {stopa, 1'b0}) set_end <= 1;
	end
	V_STORE: begin
		cu <= made;
		pos[v] <= p; sig[v] <= s; stp[v] <= q; lsig[v] <= ls; lstp[v] <= lq;
		st <= V_MIX;
	end
	V_MIX: begin mixp <= pr * $signed({1'b0, 10'd512 - f}); mixc <= cu * $signed({1'b0, f}); st <= V_MIX2; end
	V_MIX2: begin inter_r <= inter; f <= f + {1'b0, (md == 1 ? {1'b0, fnum[v][7:0]} : fnum[v])} + 1'd1; st <= V_MIX3; end
	V_MIX3: begin part <= inter_r * $signed({1'b0, vol}); st <= V_MIX4; end
	V_MIX4: begin acc <= acc + part; st <= V_NEXT; end
	V_NEXT: begin
		prev[v] <= pr; curr[v] <= cu; frac[v] <= f;
		v <= v + 1'd1;
		if (v == 7) begin
			st <= V_IDLE;
			snd <= (acc >>> 9) > 32767 ? 16'sd32767 : (acc >>> 9) < -32768 ? -16'sd32768 : acc[24:9];
		end
		else st <= V_BEGIN;
	end
	default: st <= V_IDLE;
	endcase

	if (tick) begin
		if (st == V_IDLE && !ext_wait) begin st <= V_BEGIN; v <= 0; acc <= 0; end
		else if (st == V_IDLE || st == V_EXT) hurry <= 1;
		else late <= 1;
	end
	if (hurry && st == V_IDLE && !ext_wait) begin hurry <= 0; st <= V_BEGIN; v <= 0; acc <= 0; end
	if (reset) begin
		st <= V_IDLE; rom_req <= 0; hurry <= 0; ext_wait <= 0; snd <= 0; v <= 0;
		for (int i = 0; i < 8; i++) begin prev[i] <= 0; curr[i] <= 0; frac[i] <= 10'd512; end
	end
end
endmodule
