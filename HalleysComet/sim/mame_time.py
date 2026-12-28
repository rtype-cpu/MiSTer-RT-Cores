#!/usr/bin/env python3
"""Copies the core to a folder and gives the copy MAME's timing, to compare whole games picture by picture.

  mame_time.py folder            then folder/sim/build.sh, folder/sim/obj/main/tb
Changed in the copy: the program is woken at MAME's moments (lines 56 and 112 of 256, coins at 168), the picture
lasts 1/59.50 s, drawing takes no time, and the processor starts together with a picture. The option hadj=N moves
the wake-ups by N-4 processor cycles. Run tb with ram=255 wait=1000 hitirq=0 plain=1 see=0 hadj=4, and give every
input one picture later than sim/capture.lua writes it (inputs.txt)."""
import os, shutil, sys
here = os.path.dirname(os.path.abspath(__file__)); out = sys.argv[1]
shutil.copytree(os.path.join(here, '..', 'rtl'), os.path.join(out, 'rtl'))
shutil.copytree(here, os.path.join(out, 'sim'), ignore=shutil.ignore_patterns('obj', 'roms', '__pycache__'))
def change(name, pairs):
    p = os.path.join(out, 'rtl', name); s = open(p).read()
    for a, b in pairs:
        if a not in s: sys.exit(f'{name}: not found: {a}')
        s = s.replace(a, b, 1)
    open(p, 'w').write(s)
def at(clock): return f"fc == 20'd{clock - 96} + {{11'd0, h_adj, 5'd0}} - {{13'd0, h_adj, 3'd0}}"
change('halleys_board.sv', [
    ("always @(posedge clk) pix_cnt <= pix_cnt + 1'd1;\nassign ce_pix = (pix_cnt == 7);", """wire        frz;
reg   [8:0] extra = 0;
reg  [19:0] fc = 0;                 // clocks since the border began
wire        at_border;
always @(posedge clk) if (!frz) begin
	fc <= fc + 1'd1;
	if (extra != 0) extra <= extra - 1'd1; else pix_cnt <= pix_cnt + 1'd1;
	if (at_border) begin fc <= 1; extra <= 9'd473; end
end
assign ce_pix = (pix_cnt == 7) && !frz && extra == 0;"""),
    ("wire       run   = ~paused;", "wire       run   = ~paused & ~frz;"),
    ("wire at_border = line", "assign at_border = line"),
    (".h_adj(h_adj), .v_adj(v_adj), .h(h)", ".h_adj(4'd0), .v_adj(v_adj), .h(h)"),
    ("always @(posedge clk) rst_n <= ~reset;", "always @(posedge clk) if (reset) rst_n <= 0; else if (at_border) rst_n <= 1;"),
    ("if (at_border) begin firq_n", f"if ({at(167798)}) begin firq_n"),
    ("if (at_half)   begin firq_n", f"if ({at(314622)}) begin firq_n"),
    ("if (at_coin) nmi_n", f"if ({at(461445)}) nmi_n"),
    ("if (line && v == 9'd187) nmi_n", f"if ({at(471445)}) nmi_n"),
    ("	.busy()\n", "	.busy(frz)\n")])
change('blitter.sv', [("assign busy = (st != IDLE) | g_run | g_push | (q_n != 0) | c_wait;", "assign busy = (st != IDLE && st != COMP) | g_run | g_push | (q_n != 0);")])
