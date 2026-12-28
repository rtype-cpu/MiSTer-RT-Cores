#!/usr/bin/env python3
"""Compares the video module with every picture of a MAME recording.
usage: test_video.py <recordings> [set ...]"""
import glob, os, re, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); root = sys.argv[1]
sets = sys.argv[2:] or sorted(os.listdir(root))
for s in sets:
    for d in sorted(glob.glob(os.path.join(root, s, '*'))):
        if not os.path.exists(d + '/regs.txt') or not os.path.exists(f'{here}/roms/{s}.bin'): continue
        bg, sc, fl, reg, cur = 0, 0, 0, {}, 0
        for l in open(d + '/regs.txt'):
            if l[0] == '#': continue
            f, t, n, a, v, m = l.split(); f = int(f); v = int(v, 16); m = int(m, 16)
            while cur < f: reg[cur] = (bg, sc, fl); cur += 1        # as they were when frame `cur` + 1 was drawn
            if n == 'bg' and m & 0xff00: bg = v >> 8
            if n == 'latch' and a in ('184000', '1A4000'): fl = int(a == '1A4000')
            if n == 'scroll': sc = sc & ~m | v & m
        for i in range(cur, cur + 100): reg[i] = (bg, sc, fl)
        fr = [int(re.search(r'f(\d+)_pix', p)[1]) for p in sorted(glob.glob(d + '/f*_pix_*'))]
        args = [f'{f}:{reg[f - 2][0]:x}:{reg[f - 2][1]:x}:{reg[f - 2][2]}' for f in fr]
        subprocess.run([f'{here}/obj_video/tb_video', f'{here}/roms/{s}.bin', d, *args])
