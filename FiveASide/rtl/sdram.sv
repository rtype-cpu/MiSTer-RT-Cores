// SDRAM at 96 MHz, CAS latency 2, single words with the row kept open for a run.
// The chip gets the inverted clock. Requests come from the 48 MHz side, which runs in step.
// Layout in bytes: 000000 main program, 200000 pictures (two pages of 512 KB), 300000 samples.
module sdram(
	input             clk,            // 96 MHz
	input             clk_sys,        // 48 MHz
	input             init,
	output reg        ready,

	// picture line, 512 words
	input             v_req,          // toggles
	input      [10:0] v_line,         // page, line
	output reg        v_ack,
	output reg        v_we,           // clk
	output reg  [8:0] v_wa,
	output reg [15:0] v_wd,

	// samples, one byte
	input             p_req,
	input      [19:0] p_addr,
	output reg        p_ack,
	output reg  [7:0] p_q,

	// cache lines, 8 long words
	input             i_req,
	input      [21:5] i_addr,
	output reg        i_ack,
	input       [2:0] i_ra,
	output     [31:0] i_q,
	input             c_req,
	input      [21:5] c_addr,
	output reg        c_ack,
	input       [2:0] c_ra,
	output     [31:0] c_q,

	// writes from the main processor
	input             w_push,         // clk_sys
	input      [21:2] w_addr,
	input      [31:0] w_data,
	input       [3:0] w_be,
	output            w_full,
	output            w_empty,

	// loader, one byte
	input             l_req,
	input      [21:0] l_addr,
	input       [7:0] l_data,
	output reg        l_ack,

	inout      [15:0] SDRAM_DQ,
	output reg [12:0] SDRAM_A,
	output reg  [1:0] SDRAM_BA,
	output            SDRAM_DQML,
	output            SDRAM_DQMH,
	output            SDRAM_nCS,
	output            SDRAM_nRAS,
	output            SDRAM_nCAS,
	output            SDRAM_nWE,
	output            SDRAM_CKE
);
localparam [2:0] NOP = 3'b111, ACT = 3'b011, READ = 3'b101, WRITE = 3'b100, PRE = 3'b010, REF = 3'b001, MRS = 3'b000;
reg  [2:0] cmd = NOP;
reg  [1:0] dqm = 2'b11;
reg        dq_oe = 0;
reg [15:0] dq_out, dq_in;
assign {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = cmd;
assign {SDRAM_DQMH, SDRAM_DQML} = dqm;
assign SDRAM_nCS = 1'b0;
assign SDRAM_CKE = 1'b1;
assign SDRAM_DQ  = dq_oe ? dq_out : 16'hZZZZ;
always @(posedge clk) dq_in <= SDRAM_DQ;

//---------------------------------------------------------------- write queue
reg [55:0] wq[32];
reg  [5:0] wp = 0, rp = 0, dp = 0, rp_sys = 0;   // written, taken, begun
wire [5:0] wn = wp - rp_sys;
assign w_full  = wn >= 6'd30;
assign w_empty = wn == 0;
always @(posedge clk_sys) begin
	rp_sys <= dp;
	if(w_push) begin wq[wp[4:0]] <= {w_addr,w_data,w_be}; wp <= wp + 1'd1; end
	if(init) wp <= 0;
end
reg [55:0] wh; reg wh_v = 0;       // head of the queue
reg  [5:0] wp_r = 0;

//---------------------------------------------------------------- line buffers for the caches
reg [31:0] ibuf[8], cbuf[8];
assign i_q = ibuf[i_ra];
assign c_q = cbuf[c_ra];

//---------------------------------------------------------------- chip
typedef enum logic [2:0] {BOOT,IDLE,REFR,RUN} st_t;
st_t st = BOOT;
typedef enum logic [2:0] {VID,PCM,ICF,DCF,WRQ,LDR} who_t;
who_t who;
`ifdef RLAT    // simulation: busy at random in half of the turns, now and then for up to 40 clocks
reg [5:0] rl_n = 0; reg rl_busy = 0;
always @(posedge clk) begin
	if(rl_n != 0) rl_n <= rl_n - 1'd1;
	else begin rl_busy <= $urandom_range(1) == 0; if($urandom_range(127) == 0) begin rl_busy <= 1; rl_n <= 6'($urandom_range(40)); end end
end
`endif
reg [14:0] boot = 0;
reg  [9:0] rtimer = 0;
reg        rneed = 0;
reg  [3:0] vpart;                  // next eighth of the picture line
reg        vbusy = 0;
reg  [6:0] cnt, len;
reg [20:0] ha;                     // half word address
reg [31:0] wd; reg [3:0] be; reg lowbyte;
reg  [6:0] last;
// data comes back three clocks after the READ command register is loaded
reg [2:0] rv; reg [8:0] rn0, rn1, rn2; who_t rw0, rw1, rw2; reg [15:0] hi;
reg lastv = 0; reg [8:0] lastn; who_t lastw;

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00;
	rtimer <= rtimer == 10'd740 ? 10'd0 : rtimer + 1'd1;
	if(rtimer == 10'd740) rneed <= 1;
	wp_r <= wp;
	if(!wh_v && wp_r != rp) begin wh <= wq[rp[4:0]]; wh_v <= 1; rp <= rp + 1'd1; end

	if(v_req != v_ack && !vbusy) begin vbusy <= 1; vpart <= 0; end

	rv <= {rv[1:0],1'b0};
	rn1 <= rn0; rn2 <= rn1; rw1 <= rw0; rw2 <= rw1;
	v_we <= 0;

	case(st)
	BOOT: begin
		ready <= 0; dqm <= 2'b11; boot <= boot + 1'd1; wh_v <= 0;
		if(boot == 15'd24000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if(boot == 15'd24010 || boot == 15'd24020) cmd <= REF;
		if(boot == 15'd24030) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if(boot == 15'd24040) begin st <= IDLE; ready <= 1; end
	end
	IDLE: begin
		cnt <= 0;
		begin
			logic go; logic [20:0] a;
			go = 1; a = 0;
`ifdef RLAT
			if(rl_busy && !rneed) go = 0; else
`endif
			if(rneed) begin go = 0; st <= REFR; cmd <= REF; rneed <= 0; end
			else if(vbusy)          begin who <= VID; a = {1'b1,v_line,vpart[2:0],6'd0}; len <= 7'd64; end
			else if(p_req != p_ack) begin who <= PCM; a = {2'b11,p_addr[19:1]}; len <= 7'd1; end
			else if(i_req != i_ack) begin who <= ICF; a = {i_addr,4'd0}; len <= 7'd16; end
			else if(c_req != c_ack) begin who <= DCF; a = {c_addr,4'd0}; len <= 7'd16; end
			else if(wh_v)           begin who <= WRQ; a = {wh[55:36],1'b0}; wd <= wh[35:4]; be <= wh[3:0]; wh_v <= 0; dp <= dp + 1'd1; len <= 7'd2; end
			else if(l_req != l_ack) begin who <= LDR; a = l_addr[21:1]; wd <= {2{l_data,l_data}}; be <= {~l_addr[0],l_addr[0],2'b00}; len <= 7'd1; end
			else go = 0;
			if(go) begin
				st <= RUN; ha <= a; cmd <= ACT; SDRAM_BA <= a[10:9]; SDRAM_A <= {3'd0,a[20:11]};
			end
		end
	end
	REFR: begin cnt <= cnt + 1'd1; if(cnt == 7'd6) st <= IDLE; end
	RUN: begin
		// row at 0, columns from 3 on
		cnt <= cnt + 1'd1;
		if(cnt >= 7'd2 && cnt < 7'd2 + len) begin
			SDRAM_A <= {4'd0,ha[8:0]}; ha[8:0] <= ha[8:0] + 1'd1;
			if(who == WRQ || who == LDR) begin
				cmd <= WRITE; dq_oe <= 1; dq_out <= wd[31:16]; dqm <= ~be[3:2]; SDRAM_A[12:11] <= ~be[3:2]; wd <= wd << 16; be <= be << 2;
			end else begin
				cmd <= READ; rv[0] <= 1; rn0 <= who == VID ? {vpart[2:0],6'd0} | 9'(cnt - 7'd2) : 9'(cnt - 7'd2); rw0 <= who;
			end
		end
		// two clocks after the last column, and not before the row has been open for 5
		if(cnt == ((who == WRQ || who == LDR) ? len + 7'd4 : len + 7'd3)) begin cmd <= PRE; SDRAM_A[10] <= 0; end
		if(cnt == ((who == WRQ || who == LDR) ? len + 7'd6 : len + 7'd5)) begin
			st <= IDLE;
			if(who == LDR) l_ack <= l_req;
			if(who == VID) begin vpart <= vpart + 1'd1; if(vpart[2:0] == 3'd7) begin vbusy <= 0; v_ack <= v_req; end end
		end
	end
	default: ;
	endcase

	// returning data: dq_in holds it when rv[2] is up one clock later
	lastv <= rv[2]; lastn <= rn2; lastw <= rw2;
	if(lastv) begin
		hi <= dq_in;
		case(lastw)
		VID: begin v_we <= 1; v_wa <= lastn; v_wd <= dq_in; end
		PCM: begin p_q <= p_addr[0] ? dq_in[7:0] : dq_in[15:8]; p_ack <= p_req; end
		ICF: begin if(lastn[0]) ibuf[lastn[3:1]] <= {hi,dq_in}; if(lastn[3:0]==4'd15) i_ack <= i_req; end
		DCF: begin if(lastn[0]) cbuf[lastn[3:1]] <= {hi,dq_in}; if(lastn[3:0]==4'd15) c_ack <= c_req; end
		default: ;
		endcase
	end
	if(init) begin st <= BOOT; boot <= 0; vbusy <= 0; v_ack <= v_req; p_ack <= p_req; i_ack <= i_req; c_ack <= c_req; l_ack <= l_req; rp <= 0; dp <= 0; wh_v <= 0; end
end
endmodule
