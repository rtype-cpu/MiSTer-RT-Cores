//============================================================================
//  The three 8741 chips of the board, which were never read
//
//  Two of them (both AQ-003) connect the main and the second processor: each
//  gives its last byte to the other one. The third one (AQ-004) reads the
//  controls and counts the coins. What they do is read from the two programs:
//
//  Main side (C09E data, C09F status and command)
//    after a reset  the switches SW1 can be read
//    command 1      waits for the result of the second processor's test
//    command 2      the switches SW2, which are on the other side
//    command 3      start: from now on a read gives the last byte that came. Bit 6
//                   is for the parity. The main processor sends and takes only an
//                   even number of ones, the second one only an odd number, so the
//                   chips have to change it.
//  Second side (20 data, 21 status and command)
//    command F0     the switches SW2
//    40 is written when the test was good, and comes back as soon as the main
//    side has taken it. Then a read gives the last byte that came.
//  Controls (80 data, 81 status and command)
//    data 1, 2, 4   which port is read: start buttons, player 1, player 2
//    command 80     a check, answered with 66
//    command 8x     x credits for a coin in slot A
//    command 6x     x coins in slot B for a credit
//    bit 7 of what is read is one credit
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module link8741
(
	input            clk,
	input            reset,          // also when the main processor resets the second one

	input      [4:0] sw1,            // 0 = switch on
	input      [4:0] sw2,

	input            m_wr, m_rd,     // one clock each
	input            m_a,
	input      [7:0] m_din,
	output     [7:0] m_dout,

	input            s_wr,
	input            s_a,
	input      [7:0] s_din,
	output     [7:0] s_dout,

	input            c_wr,
	input            c_rd,           // at the end of a read of port 80
	input            c_a,
	input      [7:0] c_din,
	output     [7:0] c_dout,
	input      [5:0] in_sys, in_p1, in_p2,
	input            coin_a, coin_b, // levels
	input            lockout
);

////////////////////   LINK   ////////////////////

reg  [7:0] m_data, s_data, answer;
reg        have, waiting, run;
assign m_dout = m_a ? {7'd0, ~waiting} : m_data;
assign s_dout = s_a ? 8'h01 : s_data;

always @(posedge clk) begin
	if (waiting & have) begin
		waiting <= 0; m_data <= answer;
		if (answer == 8'h40) s_data <= 8'h40;
	end
	if (m_wr & ~m_a) s_data <= {m_din[7], ~^{m_din[7], m_din[5:0]}, m_din[5:0]};
	if (m_wr &  m_a) case (m_din)
		8'd0: begin run <= 0; m_data <= 0; end
		8'd1: waiting <= 1;
		8'd2: m_data <= {1'b0, sw2, 2'b00};
		8'd3: begin run <= 1; m_data <= 0; end
		default: ;
	endcase
	if (s_wr & ~s_a) begin answer <= s_din; have <= 1; if (run) m_data <= {s_din[7], ^{s_din[7], s_din[5:0]}, s_din[5:0]}; end
	if (s_wr &  s_a & (s_din == 8'hF0)) s_data <= {1'b0, sw2, 2'b00};
	if (reset) begin m_data <= {1'b0, sw1, 2'b00}; s_data <= 0; have <= 0; waiting <= 0; run <= 0; answer <= 0; end
end

////////////////////   CONTROLS AND COINS   ////////////////////

reg  [2:0] sel;
reg        check;
reg  [3:0] credits, coins, count;
reg  [7:0] pending;
reg        a_old = 0, b_old = 0;
wire       a_in = coin_a & ~a_old & ~lockout;
wire       b_in = coin_b & ~b_old & ~lockout;
wire [3:0] count1 = count + 1'd1;
wire       b_full = b_in & (count1 >= coins);
wire [5:0] port = (sel == 3'd2) ? in_p1 : (sel == 3'd4) ? in_p2 : in_sys;
assign c_dout = c_a ? 8'h01 : check ? 8'h66 : {pending != 0, 1'b0, port};

always @(posedge clk) begin
	a_old <= coin_a; b_old <= coin_b;
	pending <= pending + (a_in ? credits : 4'd0) + b_full - (c_rd & ~c_a & ~check & (pending != 0));
	if (b_in) count <= b_full ? 4'd0 : count1;
	if (c_rd & ~c_a) check <= 0;
	if (c_wr & ~c_a & (c_din < 8'd8)) sel <= c_din[2:0];
	if (c_wr & c_a) begin
		if (c_din == 8'h80) check <= 1;
		else if (c_din[7:4] == 4'h8) credits <= c_din[3:0];
		else if (c_din[7:4] == 4'h6) coins <= c_din[3:0];
	end
	if (reset) begin sel <= 3'd1; check <= 0; pending <= 0; credits <= 4'd1; coins <= 4'd2; count <= 0; end
end

endmodule
