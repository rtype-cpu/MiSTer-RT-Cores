#!/usr/bin/env python3
"""Copies rtl/fx68k to sim/simcpu in a form Verilator accepts: the nanocode
struct is written by two kinds of process, so it is split in two."""
import os, re, shutil
here = os.path.dirname(os.path.abspath(__file__))
src, dst = os.path.join(here, "..", "rtl", "fx68k"), os.path.join(here, "simcpu")
os.makedirs(dst, exist_ok=True)
for f in ("fx68kAlu.sv", "uaddrPla.sv", "microrom.mem", "nanorom.mem"):
    shutil.copy(os.path.join(src, f), dst)
s = open(os.path.join(src, "fx68k.sv")).read()
ff = set(re.findall(r"Nanod\.(\w+)\s*<=", s))
s = re.sub(r"\bNanod\.(\w+)", lambda m: ("NanodR." if m[1] in ff else "Nanod.") + m[1], s)
for a, b in (("s_nanod Nanod;", "s_nanod Nanod, NanodR;"), (".Nanod,", ".Nanod, .NanodR,"),
             ("input s_nanod Nanod,", "input s_nanod Nanod, input s_nanod NanodR,"),
             ("output s_nanod Nanod,", "output s_nanod Nanod, output s_nanod NanodR,")):
    s = s.replace(a, b)
# RST_JUNK: a reset leaves this word in the two registers that take data from the bus. The program must run the same whatever it is.
a = "\t\tif( xToDbin & Clks.enPhi2) begin"
assert s.count(a) == 1
s = s.replace(a, "`ifdef RST_JUNK\n\t\tif (Clks.extReset) begin Irc <= `RST_JUNK; dbin <= `RST_JUNK; end else\n`endif\n" + a)
i = s.index("\t\tif( xToIrc & Clks.enPhi2)"); s = s[:i] + "`ifdef RST_JUNK\n\t\tif (!Clks.extReset)\n`endif\n" + s[i:]
open(os.path.join(dst, "fx68k.sv"), "w").write(s)
