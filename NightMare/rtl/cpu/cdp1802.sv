// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  RCA CDP1802 COSMAC
//
//  Eight clocks per machine cycle. The address stays on the bus for the whole
//  cycle, reads are taken at its end, writes are strobed at TPB. DMA and the
//  WAIT line are left out: neither board of this game uses them.
//
//  Behaviour checked against MAME's cosmac.cpp (Curt Coder, BSD-3-Clause).
//============================================================================

module cdp1802
#(parameter MAME_MODE = 0, HALF = 0)             // 1 = ports, flags and interrupts at the start of a cycle, for comparison
(
    input  logic        clk,
    input  logic        ce,           // CPU clock
    input  logic        clear,        // CLEAR pin, active high here

    input  logic        irq,          // INT pin, active high here
    input  logic  [3:0] ef,           // EF1..EF4 = ef[0]..ef[3], 1 = pin low

    output logic [15:0] addr,
    input  logic  [7:0] din,          // memory
    output logic  [7:0] dout,         // memory data, on INP the data of the port
    output logic        wr_stb,       // one clk

    output logic  [2:0] n,            // port number, 0 = no port access
    output logic        io_out,       // OUT: memory to port
    output logic        io_inp,       // INP: port to memory
    output logic        io_stb,       // one clk at the end of a port access
    input  logic  [7:0] io_din,

    output logic        q,

    output logic        dbg_inst,     // one clk when an instruction is fetched
    output logic [15:0] dbg_pc,
    output logic  [7:0] dbg_op, dbg_d
);

typedef enum logic [2:0] { INIT, FETCH, EXEC, EXEC2, INTR } state_t;
state_t st;

logic [15:0] r[0:15];                 // only written as whole words: Quartus 17.0 swaps the halves otherwise
logic  [7:0] d, t, b, op;
logic  [3:0] p, x;
logic        df, ie;
logic  [3:0] efl;
logic  [2:0] ph;

wire [3:0] i  = op[7:4];
wire [3:0] nn = op[3:0];

// which register is on the address bus
logic [3:0] rs;
always_comb begin
    rs = nn;
    if (st == FETCH) rs = p;
    else case (i)
        4'h3, 4'hc: rs = p;
        4'h6:       rs = x;
        4'h7: case (nn)
            4'h9:                   rs = 4'd2;
            4'hc, 4'hd, 4'hf:       rs = p;
            default:                rs = x;
        endcase
        4'hf: rs = (nn[3] && nn != 4'he) ? p : x;
        4'h0: rs = nn;
        default: rs = nn;
    endcase
end
wire [15:0] ra = r[rs];
assign addr = ra;

wire ex = st == EXEC;
assign io_out = ex && i == 4'h6 && !nn[3] && nn[2:0] != 0;
assign io_inp = ex && i == 4'h6 &&  nn[3] && nn[2:0] != 0;
assign n      = (io_out || io_inp) ? nn[2:0] : 3'd0;

logic [6:0] ph0;
logic irq_l;                          // MAME_MODE: taken at the start of the cycle
logic [7:0] io_l;
wire       irq_s = MAME_MODE ? irq_l : irq;
wire [7:0] io_d  = io_l;               // memory and D take the same byte, before the port sees the end of the read

logic we;
always_comb begin
    we   = 1'b0;
    dout = d;
    if (ex) case (i)
        4'h5: we = 1'b1;                                         // STR
        4'h6: if (nn[3]) begin we = 1'b1; dout = io_d; end     // INP
        4'h7: case (nn)
            4'h3: we = 1'b1;                                     // STXD
            4'h8: begin we = 1'b1; dout = t; end                 // SAV
            4'h9: begin we = 1'b1; dout = {x, p}; end            // MARK
            default: ;
        endcase
        default: ;
    endcase
end

// conditions
logic cond;
always_comb case (nn[1:0])
    2'd0: cond = 1'b1;
    2'd1: cond = q;
    2'd2: cond = d == 8'd0;
    2'd3: cond = df;
endcase
wire sb_take = nn[2] ? (efl[nn[1:0]] ^ nn[3]) : (cond ^ nn[3]);
// Cx: 0-3, 9-B long branches; 4 NOP; 5-7, 8, C-F long skips
wire is_lbr  = !nn[2] && nn != 4'h8;
wire lb_take = cond ^ nn[3];
logic ls_take;
always_comb case (nn)
    4'h4:    ls_take = 1'b0;
    4'h5:    ls_take = !q;
    4'h6:    ls_take = d != 8'd0;
    4'h7:    ls_take = !df;
    4'h8:    ls_take = 1'b1;
    4'hc:    ls_take = ie;
    4'hd:    ls_take = q;
    4'he:    ls_take = d == 8'd0;
    default: ls_take = df;
endcase

// adder: 4/C mem + D, 5/D mem - D, 7/F D - mem
wire  [7:0] op_a = nn[1] ? d : din;
wire  [7:0] op_b = nn[1] ? ~din : nn[0] ? ~d : d;
wire        cin  = i == 4'h7 ? df : nn[0];
wire  [8:0] sum  = {1'b0, op_a} + {1'b0, op_b} + {8'd0, cin};

wire irq_ok = irq_s && ie;

always_ff @(posedge clk) begin
    wr_stb   <= 1'b0;
    io_stb   <= 1'b0;
    dbg_inst <= 1'b0;
    if (ce) begin
        ph <= ph + 3'd1;
        if (ph == 3'd0 && st == EXEC) efl <= ef;
        if (ph == 3'd5) wr_stb <= we;
        if (!MAME_MODE && ph == 3'd5) io_l <= io_din;
        if (!MAME_MODE && ph == 3'd5) io_stb <= io_out;
        if (!MAME_MODE && ph == 3'd6) io_stb <= io_inp;
        if (ph == 3'd7) case (st)
            INIT: begin
                t <= {x, p};
                x <= '0;
                p <= '0;
                r[0] <= '0;
                st <= FETCH;
            end
            FETCH: begin
                op    <= din;
                r[p]  <= ra + 16'd1;
                st    <= EXEC;
                dbg_inst <= 1'b1;
                dbg_pc   <= ra;
                dbg_op   <= din;
                dbg_d    <= d;
            end
            EXEC, EXEC2: begin
                st <= (st == EXEC && i == 4'hc) ? EXEC2 :
                      irq_ok ? INTR : (op == 8'h00) ? EXEC : FETCH;
                case (i)
                    4'h0: if (nn != 0) d <= din;
                    4'h1: r[nn] <= ra + 16'd1;
                    4'h2: r[nn] <= ra - 16'd1;
                    4'h3: if (sb_take) r[p] <= {ra[15:8], din}; else r[p] <= ra + 16'd1;
                    4'h4: begin d <= din; r[nn] <= ra + 16'd1; end
                    4'h5: ;
                    4'h6: if (!nn[3]) r[x] <= ra + 16'd1;
                          else d <= io_d;
                    4'h7: case (nn)
                        4'h0, 4'h1: begin
                            r[x] <= ra + 16'd1;
                            {x, p} <= din;
                            ie <= !nn[0];
                            // the new enable counts at once
                            st <= (irq_s && !nn[0]) ? INTR : FETCH;
                        end
                        4'h2: begin d <= din; r[x] <= ra + 16'd1; end
                        4'h3: r[x] <= ra - 16'd1;
                        4'h6: begin df <= d[0]; d <= {df, d[7:1]}; end
                        4'he: begin df <= d[7]; d <= {d[6:0], df}; end
                        4'h8: ;
                        4'h9: begin t <= {x, p}; x <= p; r[2] <= ra - 16'd1; end
                        4'ha: q <= 1'b0;
                        4'hb: q <= 1'b1;
                        default: begin
                            {df, d} <= sum;
                            if (nn[3]) r[p] <= ra + 16'd1;
                        end
                    endcase
                    4'h8: d <= ra[7:0];
                    4'h9: d <= ra[15:8];
                    4'ha: r[nn] <= {ra[15:8], d};
                    4'hb: r[nn] <= {d, ra[7:0]};
                    4'hc: if (is_lbr) begin
                              if (st == EXEC) begin b <= din; r[p] <= ra + 16'd1; end
                              else r[p] <= lb_take ? {b, din} : ra + 16'd1;
                          end
                          else if (ls_take) r[p] <= ra + 16'd1;
                    4'hd: p <= nn;
                    4'he: x <= nn;
                    4'hf: begin
                        if (nn[3] && nn != 4'he) r[p] <= ra + 16'd1;
                        case (nn[2:0])
                            3'd0: d <= din;
                            3'd1: d <= d | din;
                            3'd2: d <= d & din;
                            3'd3: d <= d ^ din;
                            3'd6: if (nn[3]) begin df <= d[7]; d <= {d[6:0], 1'b0}; end
                                  else       begin df <= d[0]; d <= {1'b0, d[7:1]}; end
                            default: {df, d} <= sum;
                        endcase
                    end
                endcase
            end
            INTR: begin
                t  <= {x, p};
                x  <= 4'd2;
                p  <= 4'd1;
                ie <= 1'b0;
                st <= FETCH;
            end
            default: st <= FETCH;
        endcase
    end
    // MAME runs a cycle at once at its start, and up to 2/3 of a clock late
    ph0 <= {ph0[5:0], ce && ph == 3'd0};
    if (MAME_MODE && ph0[HALF ? 2 : 6]) begin
        irq_l  <= irq;
        io_l   <= io_din;
        io_stb <= io_out || io_inp;
    end
    if (clear) begin
        st <= INIT;
        ph <= '0;
        op <= '0;
        q  <= 1'b0;
        ie <= 1'b1;
        wr_stb <= 1'b0;
        io_stb <= 1'b0;
    end
end

`ifdef VERILATOR
initial begin
    for (int k = 0; k < 16; k++) r[k] = '0;
    d = '0; t = '0; b = '0; p = '0; x = '0; df = 1'b0;
end
`endif

endmodule
