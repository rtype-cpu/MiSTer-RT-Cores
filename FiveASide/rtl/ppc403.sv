// PowerPC 403GA integer core: fetch, decode, execute, memory.
// Runs as many instructions per second as the 25 MHz part does without wait states:
// 'tick' comes 25 million times a second and each instruction costs its cycles.
module ppc403(
	input             clk,
	input             reset,
	input             tick,
	input             irq,          // level, from the interrupt controller

	// instruction cache, answers in the next clock
	output     [20:2] if_addr,
	output            if_en,
	input      [31:0] if_data,
	input             if_hit,       // for the address of the last clock with if_en
	output     [20:2] if_pc,

	// data, launched in execute, answered in memory
	output reg        d_req,
	output     [31:0] d_addr,
	output            d_we,
	output      [1:0] d_size,       // 0 byte 1 half 2 word
	output            d_sx,
	output     [31:0] d_wdata,
	output            d_adv,        // request is taken at this clock edge
	input             d_ready,      // access now in memory stage is complete
	input      [31:0] d_rdata,
	input             d_hold,       // execute must not start a data access now

	// device control registers
	output      [7:0] dcr_num,
	output            dcr_rd,
	output            dcr_wr,
	output     [31:0] dcr_wdata,
	input      [31:0] dcr_rdata,
	input             dcr_ready,

	// for simulation
	output reg        dbg_ret,
	output reg [31:0] dbg_pc,
	output reg        dbg_int,
	output            dbg_empty,
	output            dbg_sr, output [9:0] dbg_srn, output [31:0] dbg_srv   // time base and device register reads
);

typedef enum logic [4:0] {NOP,ADD,LOG,ROT,UN,MUL,DIV,CRL,MCRF,MCRXR,MTCRF,MFCR,SPRR,SPRW,DCRR,DCRW,MSRR,MSRW,WRTEE,CMP,BR,LD,ST,LEA,TRAP,SC,RFI,EXC} op_t;

//---------------------------------------------------------------- architected state
(* ramstyle = "MLAB, no_rw_check" *) reg [31:0] gpr_a[32] /*verilator public_flat_rd*/, gpr_b[32], gpr_s[32]; // three read ports
reg [31:0] lr /*verilator public_flat_rd*/, ctr /*verilator public_flat_rd*/, cr /*verilator public_flat_rd*/, srr0, srr1, msr, evpr, sprg0, sprg1, sprg2, sprg3;
reg        so /*verilator public_flat_rd*/, ov /*verilator public_flat_rd*/, ca /*verilator public_flat_rd*/;
reg  [6:0] xbc;
reg [55:0] tb;
wire       ee = msr[15];

//---------------------------------------------------------------- pipeline control
wire mem_stall;             // memory stage not finished
wire ex_stall;              // execute not finished
wire redirect;              // from execute
wire [31:0] redir_pc;
wire id_stall;              // decode cannot hand over
wire id_more;               // decode still has micro-ops of this instruction

//---------------------------------------------------------------- fetch
reg  [31:0] pc_f;
reg         f_valid;
wire        id_take;                    // decode latch free at next edge
wire        id_br; wire [31:0] id_brpc; // unconditional branch, done in decode
wire        f_go = f_valid & if_hit & id_take;
wire [31:0] pc_n = redirect ? redir_pc : id_br ? id_brpc : f_go ? pc_f + 32'd4 : pc_f;
assign if_addr = pc_n[20:2];
assign if_en   = 1'b1;
assign if_pc   = pc_f[20:2];
always @(posedge clk) begin
	pc_f    <= pc_n;
	f_valid <= 1'b1;
	if(reset) begin pc_f <= 32'hfffffffc; f_valid <= 1'b0; end
end

//---------------------------------------------------------------- decode latch
reg [31:0] ir, pc_d;
reg        v_d;
always @(posedge clk) begin
	if(redirect | (id_br)) v_d <= 1'b0;
	else if(id_take) begin
		v_d  <= f_valid & if_hit;
		ir   <= if_data;
		pc_d <= pc_f;
	end
	if(reset) v_d <= 1'b0;
end

wire [5:0] opc = ir[31:26];
wire [4:0] rD = ir[25:21], rA = ir[20:16], rB = ir[15:11];
wire [9:0] xo = ir[10:1];
wire [31:0] simm = {{16{ir[15]}},ir[15:0]};
wire [31:0] uimm = {16'd0,ir[15:0]};

reg [5:0] seq;      // micro-op number
op_t  u_op;
reg        u_we;    reg [4:0] u_rd;
reg        u_ra0;   // RA=0 means zero
reg        u_aused, u_bused, u_sused;
reg        u_imm;   reg [31:0] u_immv;
reg        u_rc, u_oe, u_serial;
reg  [2:0] u_f;     // function within the class
reg  [2:0] u_cin;   // carry in: 0 zero, 1 one, 2 CA
reg        u_inv, u_setca, u_bm1, u_bzero;
reg  [1:0] u_size;  reg u_sx;
reg  [4:0] u_mb, u_me, u_sh;
reg        u_last;
reg  [5:0] u_cost;
reg        u_ill;

// logical functions
localparam L_AND=3'd0, L_ANDC=3'd1, L_OR=3'd2, L_ORC=3'd3, L_XOR=3'd4, L_EQV=3'd5, L_NAND=3'd6, L_NOR=3'd7;
localparam R_ROT=3'd0, R_INS=3'd1, R_SLW=3'd2, R_SRW=3'd3, R_SRA=3'd4;

always_comb begin
	u_op=NOP; u_we=0; u_rd=rD; u_ra0=0; u_aused=0; u_bused=0; u_sused=0; u_imm=0; u_immv=simm;
	u_rc=0; u_oe=0; u_serial=0; u_f=0; u_cin=0; u_inv=0; u_setca=0; u_bm1=0; u_bzero=0; u_size=2; u_sx=0;
	u_mb=ir[10:6]; u_me=ir[5:1]; u_sh=rB; u_last=1; u_cost=1; u_ill=0;
	case(opc)
	6'd3:  begin u_op=TRAP; u_aused=1; u_imm=1; end
	6'd7:  begin u_op=MUL; u_we=1; u_aused=1; u_imm=1; u_cost=4; end
	6'd8:  begin u_op=ADD; u_we=1; u_aused=1; u_imm=1; u_inv=1; u_cin=1; u_setca=1; end
	6'd10: begin u_op=CMP; u_aused=1; u_imm=1; u_immv=uimm; u_f=1; end
	6'd11: begin u_op=CMP; u_aused=1; u_imm=1; end
	6'd12: begin u_op=ADD; u_we=1; u_aused=1; u_imm=1; u_setca=1; end
	6'd13: begin u_op=ADD; u_we=1; u_aused=1; u_imm=1; u_setca=1; u_rc=1; end
	6'd14: begin u_op=ADD; u_we=1; u_aused=1; u_ra0=1; u_imm=1; end
	6'd15: begin u_op=ADD; u_we=1; u_aused=1; u_ra0=1; u_imm=1; u_immv={ir[15:0],16'd0}; end
	6'd16: begin u_op=BR; u_f=0; end
	6'd17: begin u_op=SC; u_serial=1; end
	6'd18: begin u_op=BR; u_f=1; end
	6'd19: case(xo)
		10'd0:   u_op=MCRF;
		10'd16:  begin u_op=BR; u_f=2; end
		10'd528: begin u_op=BR; u_f=3; end
		10'd50:  begin u_op=RFI; u_serial=1; end
		10'd150: u_serial=1;
		10'd33,10'd129,10'd193,10'd225,10'd257,10'd289,10'd417,10'd449: u_op=CRL;
		default: u_ill=1;
		endcase
	6'd20: begin u_op=ROT; u_f=R_INS; u_we=1; u_rd=rA; u_aused=1; u_sused=1; u_rc=ir[0]; end
	6'd21: begin u_op=ROT; u_f=R_ROT; u_we=1; u_rd=rA; u_sused=1; u_rc=ir[0]; u_imm=1; u_immv={27'd0,rB}; end
	6'd23: begin u_op=ROT; u_f=R_ROT; u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
	6'd24,6'd25,6'd26,6'd27,6'd28,6'd29: begin u_op=LOG; u_we=1; u_rd=rA; u_sused=1; u_imm=1; u_immv=opc[0]?{ir[15:0],16'd0}:uimm;
		u_f=opc[2:1]==2'd0 ?L_OR:opc[2:1]==2'd1 ?L_XOR:L_AND; u_rc=opc[2]; end
	6'd31: begin
		casez(xo)
		// arithmetic, OE in bit 9
		10'b?100001010: begin u_op=ADD; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_oe=ir[10]; end                      // add
		10'b?000001010: begin u_op=ADD; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; end           // addc
		10'b?010001010: begin u_op=ADD; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; u_cin=2; end  // adde
		10'b?011101010: begin u_op=ADD; u_we=1; u_aused=1; u_bm1=1; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; u_cin=2; end    // addme
		10'b?011001010: begin u_op=ADD; u_we=1; u_aused=1; u_bzero=1; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; u_cin=2; end  // addze
		10'b?000101000: begin u_op=ADD; u_we=1; u_aused=1; u_bused=1; u_inv=1; u_cin=1; u_rc=ir[0]; u_oe=ir[10]; end    // subf
		10'b?000001000: begin u_op=ADD; u_we=1; u_aused=1; u_bused=1; u_inv=1; u_cin=1; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; end // subfc
		10'b?010001000: begin u_op=ADD; u_we=1; u_aused=1; u_bused=1; u_inv=1; u_cin=2; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; end // subfe
		10'b?011101000: begin u_op=ADD; u_we=1; u_aused=1; u_bm1=1; u_inv=1; u_cin=2; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; end   // subfme
		10'b?011001000: begin u_op=ADD; u_we=1; u_aused=1; u_bzero=1; u_inv=1; u_cin=2; u_rc=ir[0]; u_oe=ir[10]; u_setca=1; end // subfze
		10'b?001101000: begin u_op=ADD; u_we=1; u_aused=1; u_bzero=1; u_inv=1; u_cin=1; u_rc=ir[0]; u_oe=ir[10]; end    // neg
		10'b?011101011: begin u_op=MUL; u_f=0; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_oe=ir[10]; u_cost=4; end     // mullw
		10'b?001001011: begin u_op=MUL; u_f=1; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_cost=4; end                  // mulhw
		10'b?000001011: begin u_op=MUL; u_f=2; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_cost=4; end                  // mulhwu
		10'b?111101011: begin u_op=DIV; u_f=0; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_oe=ir[10]; u_cost=33; end    // divw
		10'b?111001011: begin u_op=DIV; u_f=1; u_we=1; u_aused=1; u_bused=1; u_rc=ir[0]; u_oe=ir[10]; u_cost=33; end    // divwu
		10'd0:   begin u_op=CMP; u_aused=1; u_bused=1; end
		10'd32:  begin u_op=CMP; u_aused=1; u_bused=1; u_f=1; end
		10'd28:  begin u_op=LOG; u_f=L_AND;  u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd60:  begin u_op=LOG; u_f=L_ANDC; u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd124: begin u_op=LOG; u_f=L_NOR;  u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd284: begin u_op=LOG; u_f=L_EQV;  u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd316: begin u_op=LOG; u_f=L_XOR;  u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd412: begin u_op=LOG; u_f=L_ORC;  u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd444: begin u_op=LOG; u_f=L_OR;   u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd476: begin u_op=LOG; u_f=L_NAND; u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd922: begin u_op=UN; u_f=0; u_we=1; u_rd=rA; u_sused=1; u_rc=ir[0]; end // extsh
		10'd954: begin u_op=UN; u_f=1; u_we=1; u_rd=rA; u_sused=1; u_rc=ir[0]; end // extsb
		10'd26:  begin u_op=UN; u_f=2; u_we=1; u_rd=rA; u_sused=1; u_rc=ir[0]; end // cntlzw
		10'd24:  begin u_op=ROT; u_f=R_SLW; u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd536: begin u_op=ROT; u_f=R_SRW; u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd792: begin u_op=ROT; u_f=R_SRA; u_we=1; u_rd=rA; u_sused=1; u_bused=1; u_rc=ir[0]; end
		10'd824: begin u_op=ROT; u_f=R_SRA; u_we=1; u_rd=rA; u_sused=1; u_imm=1; u_immv={27'd0,rB}; u_rc=ir[0]; end
		10'd4:   begin u_op=TRAP; u_aused=1; u_bused=1; end
		10'd23,10'd55,10'd87,10'd119,10'd279,10'd311,10'd343,10'd375,10'd20: begin
			u_op=LD; u_we=1; u_aused=1; u_bused=1; u_ra0=~xo[5]; u_size=xo[8]?2'd1:xo[6]?2'd0:2'd2; u_sx=xo[8]&xo[6];
			if(xo[5]&&xo[4:0]==5'd23) begin u_last=seq[0]; if(seq[0]) begin u_op=LEA; u_rd=rA; u_cost=0; u_aused=0; u_bused=0; end end end
		10'd151,10'd183,10'd215,10'd247,10'd407,10'd439,10'd150: begin
			u_op=ST; u_sused=1; u_aused=1; u_bused=1; u_ra0=~xo[5]; u_size=xo[8]?2'd1:xo[6]?2'd0:2'd2;
			u_we=xo[5]; u_rd=rA; u_f=xo==10'd150; end
		10'd19:  begin u_op=MFCR; u_we=1; end
		10'd144: begin u_op=MTCRF; u_sused=1; end
		10'd512: u_op=MCRXR;
		10'd83:  begin u_op=MSRR; u_we=1; end
		10'd146: begin u_op=MSRW; u_sused=1; u_serial=1; end
		10'd131: begin u_op=WRTEE; u_sused=1; u_serial=1; end
		10'd163: begin u_op=WRTEE; u_f=1; u_serial=1; end
		10'd323: begin u_op=DCRR; u_we=1; u_serial=1; end
		10'd451: begin u_op=DCRW; u_sused=1; u_serial=1; end
		10'd339: begin u_op=SPRR; u_we=1; end
		10'd467: begin u_op=SPRW; u_sused=1; end
		10'd54,10'd86,10'd246,10'd278,10'd470,10'd454,10'd966,10'd982,10'd598,10'd854: ;
		default: u_ill=1;
		endcase
		end
	6'd32,6'd33,6'd34,6'd35,6'd40,6'd41,6'd42,6'd43: begin
		u_op=LD; u_we=1; u_aused=1; u_imm=1; u_ra0=~opc[0]; u_size=opc[3]?2'd1:opc[1]?2'd0:2'd2; u_sx=opc[3]&opc[1];
		if(opc[0]) begin u_last=seq[0]; if(seq[0]) begin u_op=LEA; u_rd=rA; u_cost=0; u_aused=0; end end end
	6'd36,6'd37,6'd38,6'd39,6'd44,6'd45: begin
		u_op=ST; u_sused=1; u_aused=1; u_imm=1; u_ra0=~opc[0]; u_size=opc[3]?2'd1:opc[1]?2'd0:2'd2; u_we=opc[0]; u_rd=rA; end
	6'd46: begin u_op=LD; u_rd=rD+seq[4:0]; u_we=(u_rd!=rA)||(rA==5'd31)||(rA==5'd0); u_aused=1; u_ra0=1; u_imm=1; u_immv=simm+{24'd0,seq,2'd0}; u_last=u_rd==5'd31; end
	6'd47: begin u_op=ST; u_rd=rA; u_sused=1; u_aused=1; u_ra0=1; u_imm=1; u_immv=simm+{24'd0,seq,2'd0}; u_last=(rD+seq[4:0])==5'd31; end
	default: u_ill=1;
	endcase
	if(u_ill) begin u_op=EXC; u_serial=1; u_we=0; u_f=1; end
end
wire [4:0] rs_n = opc==6'd47 ? rD+seq[4:0] : rD;

//---------------------------------------------------------------- register read with forwarding
wire        x_fwd; wire [4:0] x_rd; wire [31:0] x_res; wire x_isld;
wire        m_we;  wire [4:0] m_rd; wire [31:0] m_res;
function automatic logic hit(input [4:0] n, input v, input [4:0] r); hit = v && n==r; endfunction
wire [31:0] ra_v = hit(rA,x_fwd,x_rd) ? x_res : hit(rA,m_we,m_rd) ? m_res : gpr_a[rA];
wire [31:0] rb_v = hit(rB,x_fwd,x_rd) ? x_res : hit(rB,m_we,m_rd) ? m_res : gpr_b[rB];
wire [31:0] rs_v = hit(rs_n,x_fwd,x_rd) ? x_res : hit(rs_n,m_we,m_rd) ? m_res : gpr_s[rs_n];
wire a_zero = u_ra0 && rA==5'd0;
wire lduse = x_isld && ((u_aused && !a_zero && rA==x_rd) || (u_bused && rB==x_rd) || (u_sused && rs_n==x_rd));

//---------------------------------------------------------------- pace: credit in 25 MHz cycles
reg signed [14:0] credit;
wire pace_ok = ~credit[14];
wire x_v; wire m_v;

// a serialising instruction waits for the pipe to empty and holds back the next one
reg  x_serial;
wire ser_wait = (u_serial || (irq && ee && seq==0)) ? (x_v | m_v) : (x_v & x_serial);
wire d_wait;  // device access in memory stage: nothing may pass it
wire take_irq = v_d && irq && ee && seq==0;
wire id_ok    = v_d && !redirect && !lduse && !ser_wait && pace_ok && !d_wait;
wire x_free   = !mem_stall && !ex_stall;
wire id_go    = id_ok && x_free;
assign id_take = !v_d || (id_go && (u_last || take_irq));
wire [31:0] bdisp = {{6{ir[25]}},ir[25:2],2'b00};
assign id_br   = id_go && !take_irq && opc==6'd18;
assign id_brpc = ir[1] ? bdisp : pc_d + bdisp;

always @(posedge clk) begin
	if(id_go) seq <= (u_last || take_irq) ? 6'd0 : seq + 6'd1;
	if(redirect || reset) seq <= 6'd0;
	begin
		logic signed [14:0] c;
		c = credit - (id_go && !take_irq ? {9'd0,u_cost} : 15'd0);
		if(tick && !(c > 15'sd8000)) c = c + 15'sd1;
		credit <= c;
	end
	if(reset) credit <= 0;
end

//---------------------------------------------------------------- execute latch
reg        xv; op_t x_op; reg x_we; reg [4:0] x_rdr; reg [31:0] xa, xb, xs, xpc, xir;
reg        x_rc, x_oe, x_inv, x_setca, x_sx, x_first, x_lastu; reg [2:0] x_f, x_cin; reg [1:0] x_size; reg [4:0] x_mb, x_me;
reg        x_start;
assign x_v = xv;
always @(posedge clk) begin
	x_start <= 1'b0;
	if(x_free) begin
		xv <= id_go;
		x_start <= id_go;
		if(id_go) begin
			x_op    <= take_irq ? EXC : u_op;
			x_f     <= take_irq ? 3'd0 : u_f;
			x_we    <= u_we & ~take_irq;
			x_rdr   <= u_rd;
			xa      <= a_zero ? 32'd0 : ra_v;
			xb      <= u_imm ? u_immv : u_bm1 ? 32'hffffffff : u_bzero ? 32'd0 : rb_v;
			if(opc==6'd20) xb <= {27'd0,rB};
			xs      <= rs_v;
			xpc     <= pc_d; xir <= ir;
			x_rc<=u_rc; x_oe<=u_oe; x_inv<=u_inv; x_setca<=u_setca; x_sx<=u_sx; x_cin<=u_cin; x_size<=u_size; x_mb<=u_mb; x_me<=u_me;
			x_serial<=u_serial|take_irq;
			x_first <= seq==0; x_lastu <= u_last;
		end
	end
	if(reset) begin xv <= 0; x_op <= NOP; x_serial <= 0; end
end

//---------------------------------------------------------------- execute
// adder
wire [31:0] aa = x_inv ? ~xa : xa;
wire        cin = x_cin==3'd1 ? 1'b1 : x_cin==3'd2 ? ca : 1'b0;
wire [32:0] sum = {1'b0,aa} + {1'b0,xb} + {32'd0,cin};
wire        add_ov = (aa[31]==xb[31]) && (sum[31]!=aa[31]);
wire [31:0] ea = xa + xb;
// logic
reg [31:0] lg;
always_comb case(x_f)
	L_AND: lg = xs & xb;  L_ANDC: lg = xs & ~xb; L_OR: lg = xs | xb; L_ORC: lg = xs | ~xb;
	L_XOR: lg = xs ^ xb;  L_EQV: lg = ~(xs ^ xb); L_NAND: lg = ~(xs & xb); default: lg = ~(xs | xb);
endcase
// rotate and mask
wire [4:0]  rn  = (x_f==R_SRW || x_f==R_SRA) ? 5'd0 - xb[4:0] : xb[4:0];
wire [63:0] rdb = {xs,xs} << rn;
wire [31:0] rot = rdb[63:32];
wire        big = (x_f==R_SLW || x_f==R_SRW || x_f==R_SRA) && xb[5];
wire [4:0]  mb = x_f==R_SLW ? 5'd0 : (x_f==R_SRW||x_f==R_SRA) ? xb[4:0] : x_mb;
wire [4:0]  me = x_f==R_SLW ? 5'd31 - xb[4:0] : (x_f==R_SRW||x_f==R_SRA) ? 5'd31 : x_me;
wire [31:0] m1 = 32'hffffffff >> mb;
wire [31:0] m2 = 32'hffffffff << (5'd31 - me);
wire [31:0] rm = big ? 32'd0 : (mb <= me) ? (m1 & m2) : (m1 | m2);
wire [31:0] rres = (rot & rm) | (x_f==R_INS ? (xa & ~rm) : x_f==R_SRA ? ({32{xs[31]}} & ~rm) : 32'd0);
wire        sra_ca = xs[31] & (big ? |xs : |(rot & ~rm));
// count leading zeros, sign extension
reg [5:0] clz;
always_comb begin clz = 6'd32; for(int i=0;i<32;i++) if(xs[i]) clz = 6'd31 - 6'(i); end
wire [31:0] un = x_f==3'd0 ? {{16{xs[15]}},xs[15:0]} : x_f==3'd1 ? {{24{xs[7]}},xs[7:0]} : {26'd0,clz};
// multiply, three clocks
reg signed [32:0] mula, mulb; reg signed [65:0] mulp; reg [2:0] mcnt;
wire mul_done = mcnt[2];
always @(posedge clk) begin
	mula <= {x_f!=3'd2 & xa[31], xa}; mulb <= {x_f!=3'd2 & xb[31], xb};
	mulp <= mula * mulb;
	mcnt <= (xv && x_op==MUL && !x_free) ? {mcnt[1:0],x_start} : 3'd0;
	if(mul_done && !x_free) mcnt <= 3'b100;
end
wire [31:0] mres = x_f==3'd0 ? mulp[31:0] : mulp[63:32];
wire        mul_ov = mulp[63:31] != {33{mulp[31]}};
// divide, one bit per clock
reg [5:0] dcnt; reg [31:0] dq, dr, dd; reg dneg, dbad, drun, ddone;
wire dsg = x_f==3'd0;
wire [32:0] dt = {dr[31:0],dq[31]} - {1'b0,dd};
always @(posedge clk) begin
	if(xv && x_op==DIV && x_start) begin
		drun <= 1; ddone <= 0; dcnt <= 6'd32;
		dq <= (dsg && xa[31]) ? -xa : xa; dd <= (dsg && xb[31]) ? -xb : xb; dr <= 0;
		dneg <= dsg && (xa[31]^xb[31]);
		dbad <= xb==0 || (dsg && xa==32'h80000000 && xb==32'hffffffff);
	end else if(drun) begin
		if(dcnt!=0) begin
			dcnt <= dcnt - 1'd1;
			dq <= {dq[30:0],~dt[32]};
			dr <= dt[32] ? {dr[30:0],dq[31]} : dt[31:0];
		end else begin
			drun <= 0; ddone <= 1;
			dq <= dbad ? {32{dsg & xa[31]}} : dneg ? -dq : dq;
		end
	end
	if(x_free || reset) begin ddone <= 0; drun <= 0; end
end
// compare
wire cmp_eq = xa==xb;
wire cmp_lt = x_f[0] ? (xa < xb) : ($signed(xa) < $signed(xb));
wire [3:0] cmpr = {cmp_lt, ~cmp_lt & ~cmp_eq, cmp_eq, so};
wire tlt = $signed(xa) < $signed(xb), tltu = xa < xb;
wire trap = (xir[25]&tlt) | (xir[24]&~tlt&~cmp_eq) | (xir[23]&cmp_eq) | (xir[22]&tltu) | (xir[21]&~tltu&~cmp_eq);
// condition register logic
wire ca1 = cr[31-xir[20:16]], cb1 = cr[31-xir[15:11]];
reg  crl;
always_comb case(xir[10:1])
	10'd33: crl=~(ca1|cb1); 10'd129: crl=ca1&~cb1; 10'd193: crl=ca1^cb1; 10'd225: crl=~(ca1&cb1);
	10'd257: crl=ca1&cb1; 10'd289: crl=ca1~^cb1; 10'd417: crl=ca1|~cb1; default: crl=ca1|cb1;
endcase
// special registers
wire [9:0] spr = {xir[15:11],xir[20:16]};
wire [31:0] xer = {so,ov,ca,22'd0,xbc};
reg [31:0] sprv;
always_comb case(spr)
	10'd1: sprv=xer; 10'd8: sprv=lr; 10'd9: sprv=ctr; 10'd26: sprv=srr0; 10'd27: sprv=srr1;
	10'd272: sprv=sprg0; 10'd273: sprv=sprg1; 10'd274: sprv=sprg2; 10'd275: sprv=sprg3;
	10'd287: sprv=32'h00200000; 10'd982: sprv=evpr; 10'd989: sprv=tb[31:0]; 10'd988: sprv={8'd0,tb[55:32]};
	default: sprv=32'd0;
endcase
assign dcr_num   = {xir[13:11],xir[20:16]};
assign dcr_wdata = xs;
assign dcr_rd    = xv && x_op==DCRR && !m_v;
assign dcr_wr    = xv && x_op==DCRW && x_start;
reg dcr_w1;
always @(posedge clk) dcr_w1 <= x_start;

reg [31:0] last_ea;
reg [31:0] res;
always_comb case(x_op)
	ADD: res=sum[31:0]; LOG: res=lg; ROT: res=rres; UN: res=un; MUL: res=mres; DIV: res=dq; MFCR: res=cr; SPRR: res=sprv; MSRR: res=msr; DCRR: res=dcr_rdata;
	LEA: res=last_ea; default: res=ea;
endcase

assign ex_stall = xv && (
	(x_op==MUL && !mul_done) || (x_op==DIV && !ddone) ||
	((x_op==LD || x_op==ST) && d_hold) ||
	((x_op==DCRR || x_op==DCRW) && (x_start || !dcr_ready)));

// branches
wire [31:0] ctr1 = ctr - 32'd1;
wire bo_ctr = xir[23] | ((ctr1!=0) ^ xir[22]);
wire bo_cr  = xir[25] | (cr[31-xir[20:16]] == xir[24]);
wire br_tk  = (x_f==3'd1) ? 1'b0 : bo_ctr & bo_cr; // plain branches are already done in decode
wire [31:0] br_t = x_f==3'd2 ? {lr[31:2],2'b00} : x_f==3'd3 ? {ctr[31:2],2'b00} : (xir[1] ? 32'd0 : xpc) + {{16{xir[15]}},xir[15:2],2'b00};
wire is_exc = x_op==EXC || x_op==SC || (x_op==TRAP && trap);
wire x_done = xv && x_free;
assign redirect = x_done && ((x_op==BR && br_tk) || is_exc || x_op==RFI);
wire [15:0] vec = x_op==SC ? 16'h0c00 : (x_op==TRAP || x_f==3'd1) ? 16'h0700 : 16'h0500;
assign redir_pc = is_exc ? {evpr[31:16],vec} : x_op==RFI ? {srr0[31:2],2'b00} : br_t;

always @(posedge clk) begin
	if(tick) tb <= tb + 1'd1;
	if(x_done) begin
		if(x_op==LD || x_op==ST) last_ea <= ea;
		// condition register
		if(x_op==CMP) cr[31-{xir[25:23],2'b00} -: 4] <= cmpr;
		if(x_op==MCRF) cr[31-{xir[25:23],2'b00} -: 4] <= cr[31-{xir[20:18],2'b00} -: 4];
		if(x_op==MCRXR) cr[31-{xir[25:23],2'b00} -: 4] <= {so,ov,ca,1'b0};
		if(x_op==CRL) cr[31-xir[25:21]] <= crl;
		if(x_op==MTCRF) for(int i=0;i<8;i++) if(xir[12+i]) cr[4*i +: 4] <= xs[4*i +: 4];
		if(x_op==ST && x_f[0]) cr[31:28] <= {3'b001,so};
		if(x_rc && x_we) cr[31:28] <= {res[31], ~res[31] & (|res), ~(|res), so | (x_oe & (x_op==ADD ? add_ov : x_op==MUL ? mul_ov : x_op==DIV ? dbad : 1'b0))};
		// fixed point exceptions
		if(x_op==ADD && x_setca) ca <= sum[32];
		if(x_op==ROT && x_f==R_SRA) ca <= sra_ca;
		if(x_oe) begin ov <= x_op==ADD ? add_ov : x_op==MUL ? mul_ov : dbad; so <= so | (x_op==ADD ? add_ov : x_op==MUL ? mul_ov : dbad); end
		if(x_op==MCRXR) {so,ov,ca} <= 3'd0;
		// branch registers
		if(x_op==BR) begin
			if(x_f!=3'd1 && !xir[23]) ctr <= ctr1;
			if(xir[0]) lr <= xpc + 32'd4;
		end
		if(x_op==SPRW) case(spr)
			10'd1: begin {so,ov,ca} <= xs[31:29]; xbc <= xs[6:0]; end
			10'd8: lr <= xs; 10'd9: ctr <= xs; 10'd26: srr0 <= xs; 10'd27: srr1 <= xs;
			10'd272: sprg0 <= xs; 10'd273: sprg1 <= xs; 10'd274: sprg2 <= xs; 10'd275: sprg3 <= xs;
			10'd982: evpr <= xs; 10'd989: tb[31:0] <= xs; 10'd988: tb[55:32] <= xs[23:0];
			default: ;
		endcase
		if(x_op==MSRW) msr <= xs;
		if(x_op==WRTEE) msr[15] <= x_f[0] ? xir[15] : xs[15];
		if(is_exc) begin srr0 <= x_op==SC ? xpc + 32'd4 : xpc; srr1 <= msr; msr[15] <= 0; msr[14] <= 0; msr[18] <= 0; end
		if(x_op==RFI) msr <= srr1;
	end
	if(reset) begin msr <= 0; evpr <= 0; tb <= 0; {so,ov,ca} <= 0; xbc <= 0; cr <= 0; end
end

// data access
assign d_addr  = ea;
assign d_we    = x_op==ST;
assign d_size  = x_size;
assign d_sx    = x_sx;
assign d_wdata = xs;
assign d_adv   = x_free;
always_comb d_req = xv && (x_op==LD || x_op==ST) && !mem_stall && !d_hold;

//---------------------------------------------------------------- memory latch, write back
reg mv, mwe, mld, mmem; reg [4:0] mrd; reg [31:0] mres_r;
assign m_v = mv;
always @(posedge clk) begin
	if(!mem_stall) begin
		mv     <= xv && !ex_stall;
		mwe    <= xv && !ex_stall && x_we;
		mld    <= x_op==LD;
		mmem   <= xv && !ex_stall && (x_op==LD || x_op==ST);
		mrd    <= x_rdr;
		mres_r <= res;
	end
	if(reset) begin mv <= 0; mwe <= 0; mmem <= 0; end
end
assign mem_stall = mmem && !d_ready;
assign m_we  = mwe;
assign m_rd  = mrd;
assign m_res = mld ? d_rdata : mres_r;
assign x_fwd = xv && x_we && x_op!=LD;
assign x_rd  = x_rdr;
assign x_res = res;
assign x_isld = xv && x_op==LD && x_we;
assign d_wait = 1'b0;
always @(posedge clk) if(mwe && !mem_stall) begin gpr_a[mrd] <= m_res; gpr_b[mrd] <= m_res; gpr_s[mrd] <= m_res; end

always @(posedge clk) begin
	dbg_ret <= x_done && x_lastu;
	dbg_int <= x_done && x_op==EXC && x_f==3'd0;
	if(x_done) dbg_pc <= xpc;
end
assign dbg_empty = ~xv & ~mv;
assign dbg_sr = x_done && (x_op==SPRR || x_op==DCRR); assign dbg_srn = {x_op==DCRR,1'b0,dcr_num}; assign dbg_srv = res;
endmodule
