#!/usr/bin/env python3
# show.py <in> <out> name...   copies a source file and makes the named signals visible for tb.cpp
import re,sys
s=open(sys.argv[1]).read()
for n in sys.argv[3:]:
    s,k=re.subn(r'^(\s*(?:output\s+)?(?:input\s+)?(?:\(\*.*?\*\)\s*)?(?:reg|wire|input|output)\b[^;=]*?\b'+n+r'\b(?:\[[^\]]*\])?)(?=\s*[,;=)]|\s*$)',r'\1 /*verilator public_flat_rd*/',s,count=1,flags=re.M)
    if k!=1: sys.exit('not found: '+n)
open(sys.argv[2],'w').write(s)
