#!/usr/bin/env python3
"""Copies rtl to sim/chk for build_check.sh, with the memories as bad as they may be:
- a block RAM gives a random word for an address written in the same clock through the other port; the program cache's
  tag gives the one that looks right, the worst case. Each such read is counted.
- the SDRAM controller starts each access after a random wait, now and then a long one.
usage: make_check.py [rtl folder]"""
import os, re, shutil, sys
here = os.path.dirname(os.path.abspath(__file__)); rtl = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "rtl"); dst = os.path.join(here, "chk")
os.makedirs(dst, exist_ok=True)
def f(name, *subs):
    s = open(os.path.join(rtl, name)).read()
    for a, b, n in subs:
        assert s.count(a) == n, (name, a, s.count(a)); s = s.replace(a, b)
    open(os.path.join(dst, os.path.basename(name)), "w").write(s)
CNT = "\tint unsigned hits /*verilator public_flat_rd*/ = 0;\n"
f("mem.sv"); f("video.sv"); f("short_line.sv"); f("crtc.sv"); f("ymz280b.sv")
s = open(os.path.join(rtl, "ram16.sv")).read(); b = "b_q" if "b_q <= {hi" in s else "b_dout"; q = ("a_q", "b_q") if "a_q <= mem" in s else ("a_dout", "b_dout")
f("ram16.sv",
  (f"{b} <= {{hi[b_addr], lo[b_addr]}};", f"{b} <= {{(a_we[1] && a_addr == b_addr) ? 8'($urandom) : hi[b_addr], (a_we[0] && a_addr == b_addr) ? 8'($urandom) : lo[b_addr]}};", 1),
  (f"else {q[0]} <= mem[a_addr];", f"else {q[0]} <= (b_we && a_addr == b_addr) ? 8'($urandom) : mem[a_addr];", 1),
  (f"else {q[1]} <= mem[b_addr];", f"else {q[1]} <= (a_we && a_addr == b_addr) ? 8'($urandom) : mem[b_addr];", 1),
  ("\toutput logic [15:0]   b_dout\n);\n", "\toutput logic [15:0]   b_dout\n);\n" + CNT + "\talways_ff @(posedge clk) if (|a_we && a_addr == b_addr) hits <= hits + 1;\n", 1),
  ("output logic [7:0] b_dout\n);\n", "output logic [7:0] b_dout\n);\n" + CNT + "\talways_ff @(posedge clk) if ((a_we || b_we) && a_addr == b_addr) hits <= hits + 1;\n", 1))
f("board.sv",
  ("c_q <= c_mem[c_rd[10:0]]; c_tq <= c_tag[c_rd[10:0]];",
   "if (prg_req && prg_ok && prg_ra[10:0] == c_rd[10:0]) begin c_q <= {$urandom, $urandom}; c_tq <= {1'b0, c_rd[16:11]}; c_hits <= c_hits + 1; end\n"
   "\t\telse begin c_q <= c_mem[c_rd[10:0]]; c_tq <= c_tag[c_rd[10:0]]; end", 1),
  ("\tlogic [11:0] c_clr;\n", "\tlogic [11:0] c_clr; int unsigned c_hits /*verilator public_flat_rd*/ = 0;\n", 1))
f("tile_layer.sv",
  ("pix <= buf_[{~bank, rd_x}];", "pix <= (st == DRAW && x[8:0] == rd_x && bank == ~bank) ? 12'($urandom) : buf_[{~bank, rd_x}];", 1))
f("sprite_line.sv",
  ("if (!stall) rec <= list[sc[9:0]];", "if (!stall) begin\n\t\tif (cp_v && cp_w == 5 && cp_n == sc[9:0] && !sc[10]) begin rec <= {$urandom, $urandom, $urandom}; hits <= hits + 1; end else rec <= list[sc[9:0]];\n\tend", 1),
  ("\tlogic [10:0] sc; ", CNT + "\tlogic [10:0] sc; ", 1))
f("sdram/sdram.sv",
  ("if(state == STATE_IDLE && mode == MODE_NORMAL) begin", "if (state != STATE_IDLE) rwait <= ($urandom % 64 == 0) ? 6'($urandom) : 6'($urandom % 4); else if (rwait != 0) rwait <= rwait - 6'd1;\n\tif(state == STATE_IDLE && mode == MODE_NORMAL && rwait == 0) begin", 1),
  ("reg [1:0] mode;", "reg [5:0] rwait = 0;\nreg [1:0] mode;", 1))
shutil.copy(os.path.join(here, "board_mem.sv"), dst)
