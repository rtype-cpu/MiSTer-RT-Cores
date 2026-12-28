// CTC 0 channel 2 as MAME counts it: a new time constant restarts it at once, with the clock chosen at that moment
reg        mzc = 0, m_next = 0;
reg [15:0] m_per = 0, m_cnt = 0;
reg  [7:0] m_sel = 0, m_clk = 0;
always @(posedge clk) begin
	mzc <= 0; m_sel <= ay1_a;
	if ((ay1_a ^ m_sel) & 8'h60) m_clk <= ay1_a[6] ? 8'd40 : ay1_a[5] ? 8'd80 : ay1_a[4] ? 8'd160 : 8'd0;
	if (m_per != 0) begin
		m_cnt <= m_cnt + 1'd1;
		if (m_cnt == m_per - 1'd1) begin m_cnt <= 0; mzc <= 1; end
	end
	if (io_wr_stb & a[7:0] == 8'h02) begin
		if (m_next) begin m_next <= 0; m_per <= (dout == 0 ? 16'd256 : {8'd0, dout}) * m_clk; m_cnt <= 0; end
		else if (dout[0]) begin m_next <= dout[2]; if (dout[1]) m_per <= 0; end
	end
	if (reset | cpu_reset) begin m_per <= 0; m_next <= 0; m_clk <= 0; m_sel <= 0; end
end
