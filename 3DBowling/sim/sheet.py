#!/usr/bin/env python3
"""sheet.py out.png in.pgm ... : the pictures side by side"""
import sys
from PIL import Image
i = [Image.open(f).convert('L') for f in sys.argv[2:]]; o = Image.new('L', (232 * min(5, len(i)), 264 * ((len(i) + 4) // 5)), 90)
for n, p in enumerate(i): o.paste(p, (n % 5 * 232 + 4, n // 5 * 264 + 4))
o.save(sys.argv[1])
