// Sound board: a small ROM sequencer drives the Hitachi HD38880 speech chip
// (all effects, jingles and voices). An Epson 7910 melody chip plays the tune.
//
// The sheet of the schematics with this part is missing. The sequencer is
// worked out from the contents of its two ROMs. Its step rate is a guess.
module sound #(parameter CK8 = 6000)
(
	input             clk,        // 48 MHz
	input             reset,
	input             pause,
	input             mute,
	input       [7:0] cmd,
	input             cmd_we,

	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	output reg [15:0] audio,
	output            busy
);

////////////////   SEQUENCER   ////////////////
// "seq" holds 32 pages of 64 steps. A step with bit 7 set puts bits 3-0 on the
// chip's bus, bit 4 is the strobe. A step with bit 7 clear can end the page:
// when bit 6 falls, bits 4-0 choose where in "map" the next page is found.

wire [7:0] seq_q, map_q;
reg  [4:0] page, sel;
reg  [5:0] step;
reg  [7:0] cur;
reg  [9:0] tick;
reg  [1:0] load;
reg        quiet;
wire [4:0] num = cmd[4:0];

dpram #(11) seq (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:11] == 5'b01100), .a_dout(), .b_addr({page, step}), .b_dout(seq_q));
dpram #(11) map (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:11] == 5'b01101), .a_dout(), .b_addr({1'b0, sel, num}), .b_dout(map_q));

wire       strobe_old = cur[7] & cur[4];
wire       strobe_new = seq_q[7] & seq_q[4];
reg        chip_we, tune_on, tune_off, stop;
reg  [3:0] chip_d;

always @(posedge clk) begin
	chip_we  <= 0;
	tune_on  <= 0;
	tune_off <= 0;
	stop     <= 0;
	if (cmd_we) begin
		// a new command starts again from the first stage
		sel   <= 0;
		load  <= 1;
		quiet <= (cmd[4:0] == 0);
		stop  <= (cmd[4:0] == 0);
	end
	else if (load != 0) begin
		load <= load + 1'd1;
		if (load == 3) begin
			page <= map_q[4:0];
			step <= 0;
			cur  <= 0;
			tick <= 0;
			if (sel == 0) begin
				tune_on  <= map_q[7];
				tune_off <= map_q[6] | quiet;
			end
		end
	end
	else if (!pause) begin
		tick <= tick + 1'd1;
		if (&tick) begin
			cur    <= seq_q;
			step   <= step + 1'd1;
			chip_d <= cur[3:0];
			chip_we <= strobe_old & ~strobe_new;
			if (cur[6] & ~seq_q[7] & ~seq_q[6] & (seq_q[4:0] != 0)) begin
				sel  <= seq_q[4:0];
				load <= 1;
			end
		end
	end
	if (reset) begin
		sel   <= 0;
		load  <= 0;
		page  <= 0;
		step  <= 0;
		cur   <= 0;
		quiet <= 1;
		stop  <= 1;
		tune_off <= 1;
	end
end

////////////////   SPEECH   ////////////////

wire        [13:0] sp_a;
wire         [7:0] sp_q;
wire signed [15:0] speech;

dpram #(14) speech_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[15]), .a_dout(), .b_addr(sp_a), .b_dout(sp_q));

hd38880 #(CK8) hd38880
(
	.clk(clk), .reset(reset), .pause(pause), .stop(stop),
	.d(chip_d), .d_we(chip_we), .rom_a(sp_a), .rom_q(sp_q),
	.out(speech), .busy(busy)
);

////////////////   MELODY   ////////////////

wire signed [15:0] tune;
melody melody (.clk(clk), .reset(reset), .pause(pause), .start(tune_on), .stop(tune_off), .out(tune));

////////////////   MIX   ////////////////
// The recordings of the speech fall off above about 1 kHz. One RC stage,
// 1.5 kHz, on the stepped 8 kHz output comes close to that.

reg         [9:0] ct = 0;
reg signed [21:0] lp;
wire signed [22:0] lp_d = $signed({speech, 6'd0}) - lp;
wire signed [16:0] mix  = $signed(lp[21:6]) + tune;
always @(posedge clk) begin
	if (pause) audio <= 0;
	else ct <= (ct == 999) ? 10'd0 : ct + 1'd1;
	if (ct == 999 && !pause) begin              // 48 kHz
		lp    <= lp + (lp_d >>> 3) + (lp_d >>> 4);
		audio <= mute ? 16'd0 : (mix[16] != mix[15]) ? {mix[16], {15{~mix[16]}}} : mix[15:0];
	end
	if (reset) lp <= 0;
end

endmodule
