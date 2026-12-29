// Hitachi HD38880 speech synthesizer with its HD38882 ROMs (PARCOR, 8 kHz).
//
// Commands come as 4-bit values. Used by this board: ADSET (2, five address
// digits, low first), INT1 (4), INT2 (6), SYSPD (8), STOP (10), CONDT (11) and
// START (12). INT2 bit 3 picks 48 instead of 96 bits for each 20 ms.
//
// The frame layout was found from the game's ROMs. In the 48-bit mode the
// chip's own tables are not known; k48.sv has estimates that were fitted to
// recordings of the board. The 96-bit mode needs no tables.
module hd38880 #(parameter CK8 = 6000)   // 48 MHz / 6000 = 8 kHz
(
	input                    clk,      // 48 MHz
	input                    reset,
	input                    pause,
	input                    stop,
	input              [3:0] d,
	input                    d_we,
	output            [13:0] rom_a,
	input              [7:0] rom_q,
	output reg signed [15:0] out,
	output reg               busy
);

////////////////   COMMANDS   ////////////////

reg  [2:0] args;
reg  [3:0] op;
reg [19:0] addr;
reg        short_mode;                  // 48 bits for a frame
reg        go, halt;
always @(posedge clk) begin
	go   <= 0;
	halt <= stop;
	if (d_we) begin
		if (args != 0) begin
			args <= args - 1'd1;
			if (op == 2) addr <= {d, addr[19:4]};
			if (op == 6) short_mode <= d[3];
		end
		else begin
			op <= d;
			case (d)
				2:       args <= 5;
				4, 6, 8: args <= 1;
				10:      halt <= 1;
				12:      go   <= 1;
				default: ;
			endcase
		end
	end
	if (reset | stop) args <= 0;
	if (reset) begin
		short_mode <= 0;
		addr <= 0;
	end
end

////////////////   FRAMES AND FILTER   ////////////////

localparam IDLE = 0, FETCH = 1, FIELD = 2, TABLE = 3, STORE = 4, WAIT = 5, BLEND = 6, PULSE = 7, STAGE = 8, MULA = 9, SUBA = 10, MULB = 11, ADDB = 12, DONE = 13;
reg  [3:0] st;
reg [12:0] ck8;
reg [16:0] bp;                          // bit position in the ROM
reg  [3:0] field, nbit, got;
reg  [9:0] v;
reg        rwait, endf;
reg  [7:0] smp;                         // 0..159 in a frame
reg  [4:0] sub;                         // 0..19 in a step of the blend
reg  [3:0] n;

// fields: 0 amplitude, 1 pitch, 2 repeat (96) or unused bit (48), 3..12 k1..k10
always @* begin
	if (short_mode) case (field)
		0, 2:    nbit = 6;                  // here field 2 is the pitch
		1:       nbit = 1;
		3:       nbit = 7;
		4:       nbit = 5;
		default: nbit = 3;
	endcase
	else case (field)
		0, 1:    nbit = 7;
		2:       nbit = 1;
		3, 4, 5: nbit = 10;
		6, 7, 8: nbit = 8;
		default: nbit = 7;
	endcase
end
assign rom_a = bp[16:3];

// target, current (3 more bits) and step for amplitude, pitch and k1..k10
reg  signed [10:0] tgt[12];
reg  signed [14:0] now[12];
reg  signed [11:0] inc[12];
reg         [7:0] amp_new, pit_new;
wire signed [10:0] k48;
wire         [7:0] amp48;
k48 k48_table (.clk(clk), .en(st == FIELD), .idx(field - 4'd3), .code(v[6:0]), .k(k48));
amp48 amp48_table (.clk(clk), .en(st == FIELD), .code(v[5:0]), .amp(amp48));

reg         voiced_now, sound_now, jump;
reg   [7:0] per;
reg  [22:0] noise = 1;

reg  signed [21:0] f;
reg  signed [21:0] b[11];
reg  signed [21:0] ma;
reg  signed [10:0] mk;
reg  signed [32:0] mp;
wire signed [21:0] mr = (mp + 33'sd256) >>> 9;

wire signed [22:0] f15 = f + (f >>> 1);    // 96 = one step of the amplitude

function signed [21:0] sat(input signed [22:0] a);
	sat = (a[22] != a[21]) ? {a[22], {21{~a[22]}}} : a[21:0];
endfunction

wire [7:0] per_now = (now[1] + 15'sd4) >>> 3;
wire [7:0] per48   = (v == 0) ? 8'd0 : (v < 36) ? v[7:0] + 8'd15 : {v[6:0], 1'b0} - 8'd22;
wire       new_voiced = (pit_new != 0);

integer j;
always @(posedge clk) begin
	mp <= ma * mk;
	if (ck8 != CK8 - 1 && !pause) ck8 <= ck8 + 1'd1;

	case (st)
	IDLE: begin
		busy <= 0;
		out  <= 0;
		ck8  <= 0;
	end

	// read one bit of the frame
	FETCH: begin
		rwait <= 1;
		if (rwait) begin
			rwait <= 0;
			v[got] <= rom_q[bp[2:0]];
			bp  <= bp + 1'd1;
			got <= got + 1'd1;
			if (got == nbit - 1'd1) st <= FIELD;
			// six ones end the phrase
			if (field == 0 && got == 5 && v[4:0] == 5'h1F && rom_q[bp[2:0]]) endf <= 1;
		end
	end
	FIELD: st <= TABLE;                 // the tables take one clock
	TABLE: st <= STORE;
	STORE: begin
		got   <= 0;
		v     <= 0;
		field <= field + 1'd1;
		st    <= FETCH;
		if (field == 0) begin
			amp_new <= short_mode ? amp48 : v[7:0];
			if (endf) st <= IDLE;
			else if (v == 0) begin      // a silent frame has no more fields
				pit_new <= 0;
				st <= WAIT;
			end
		end
		else if (short_mode ? (field == 2) : (field == 1)) pit_new <= short_mode ? per48 : v[7:0];
		else if (field == 2) begin
			if (v[0]) st <= WAIT;       // repeat: keep k1..k10
		end
		else if (field >= 3) begin
			if (short_mode) tgt[field - 1] <= k48;
			else case (field)
				3, 4, 5: tgt[field - 1] <= -{v[9], v[9:0]};
				6, 7, 8: tgt[field - 1] <= -{v[7], v[7:0], 2'd0};
				default: tgt[field - 1] <= -{v[6], v[6:0], 3'd0};
			endcase
			if (field == 12) st <= WAIT;
		end
	end

	// a frame is there; start it
	WAIT: begin
		tgt[0] <= amp_new;
		tgt[1] <= pit_new;
		jump   <= (new_voiced != voiced_now) | ~sound_now;
		smp    <= 0;
		sub    <= 0;
		n      <= 0;
		st     <= BLEND;
	end

	// eight times in a frame: move amplitude, pitch and k one step on
	BLEND: begin
		if (sub == 0) begin
			if (jump) now[n] <= {tgt[n][10], tgt[n], 3'd0};
			else if (smp == 0) begin
				inc[n] <= tgt[n] - (now[n] >>> 3);
				now[n] <= now[n] + tgt[n] - (now[n] >>> 3);
			end
			else now[n] <= now[n] + inc[n];
			n <= n + 1'd1;
			if (n == 11) st <= PULSE;
		end
		else st <= PULSE;
	end

	PULSE: begin
		noise <= {noise[21:0], noise[22] ^ noise[17]};
		if (now[1] != 0) begin
			per <= per + 1'd1;
			f   <= 0;
			if (per + 1'd1 >= per_now) begin
				per <= 0;
				f   <= {now[0], 3'd0};
			end
		end
		else f <= noise[0] ? {now[0], 3'd0} : -{now[0], 3'd0};
		n  <= 9;
		st <= STAGE;
	end

	// lattice, 64 = one step of the amplitude
	STAGE: begin ma <= b[n]; mk <= now[n + 2] >>> 3; st <= MULA; end
	MULA:  st <= SUBA;
	SUBA:  begin f <= sat(f - mr); ma <= sat(f - mr); st <= MULB; end
	MULB:  begin st <= ADDB; end
	ADDB:  begin
		b[n + 1] <= sat(b[n] + mr);
		n  <= n - 1'd1;
		st <= (n == 0) ? DONE : STAGE;
	end

	DONE: if (ck8 == CK8 - 1 && !pause) begin
		ck8  <= 0;
		b[0] <= f;
		out  <= (f15[22:15] == {8{f15[22]}}) ? f15[15:0] : {f15[22], {15{~f15[22]}}};
		smp  <= smp + 1'd1;
		sub  <= (sub == 19) ? 5'd0 : sub + 1'd1;
		n    <= 0;
		st   <= BLEND;
		if (smp == 159) begin
			voiced_now <= (tgt[1] != 0);
			sound_now  <= (tgt[0] != 0);
			field <= 0;
			st    <= FETCH;
		end
	end
	endcase

	if (st != FETCH) rwait <= 0;
	if (go) begin
		st    <= FETCH;
		busy  <= 1;
		bp    <= {addr[13:0], 3'd0};
		field <= 0;
		got   <= 0;
		v     <= 0;
		endf  <= 0;
		ck8   <= 0;
		per   <= 0;
		voiced_now <= 0;
		sound_now  <= 0;
		for (j = 0; j < 12; j = j + 1) begin tgt[j] <= 0; now[j] <= 0; end
		for (j = 0; j < 11; j = j + 1) b[j] <= 0;
	end
	if (reset | halt) begin
		st   <= IDLE;
		busy <= 0;
	end
end

endmodule
