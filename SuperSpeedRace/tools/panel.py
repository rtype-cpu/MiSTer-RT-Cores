#!/usr/bin/env python3
"""Draws the score panel (248 x 48, upright) and writes rtl/panel.hex: one byte a place, address row * 256 + column.
0 nothing, 1-7 words (see frame.sv), else (digit + 1) * 8 + segment (0-6 = a-g)."""
import os, sys
F = {'0':'0E11131519110E','1':'040C040404040E','2':'0E11010204081F','3':'1F02040201110E','4':'02060A121F0202','5':'1F101E0101110E',
 'S':'0F10100E01011E','T':'1F040404040404','N':'11191513111111','D':'1C12111111121C','R':'1E11111E141211','H':'1111111F111111',
 'C':'0E11101010110E','O':'0E11111111110E','E':'1F10101E10101F','I':'0E04040404040E','M':'111B1515111111','G':'0E11101713110F',
 'A':'0E11111F111111','V':'11111111110A04','X':'11110A040A1111','P':'1E11111E101010','L':'1010101010101F','Y':'1111110A040404','W':'11111115151B11',' ':'0'*14}
m = [[0] * 256 for _ in range(64)]
def text(x, y, s, c):
    for ch in s:
        for r in range(7):
            b = int(F[ch][2*r:2*r+2], 16)
            for k in range(5):
                if b >> (4 - k) & 1: m[y + r][x + k] = c
        x += 6
def digit(x, y, n, w, h, t):
    """seven segments, t thick, with one dark place between them"""
    c = lambda s: (n + 1) * 8 + s
    mid = y + (h - t) // 2
    def box(x0, y0, x1, y1, s):
        for yy in range(y0, y1):
            for xx in range(x0, x1): m[yy][xx] = c(s)
    box(x + 1, y, x + w - 1, y + t, 0); box(x + 1, mid, x + w - 1, mid + t, 6); box(x + 1, y + h - t, x + w - 1, y + h, 3)
    v = 1 if t == 1 else 2
    box(x, y + 1, x + v, mid, 5); box(x + w - v, y + 1, x + w, mid, 1)
    box(x, mid + 1, x + v, y + h - 1, 4); box(x + w - v, mid + 1, x + w, y + h - 1, 2)
for p, s in enumerate(('1ST', '2ND', '3RD', '4TH', '5TH')):
    x0 = 4 + 46 * p             # the tube of a cabinet can hide the last places at the right
    text(x0 + 11, 1, s, 1)
    for d in range(4): digit(x0 + 10 * d, 10, 4 * p + d, 8, 12, 2)
text(4, 33, 'TIME', 2)
for d in range(2): digit(30 + 13 * d, 26, 24 + d, 11, 20, 3)
text(66, 33, 'SCORE', 1)
for d in range(4): digit(98 + 13 * d, 26, 20 + d, 11, 20, 3)
text(154, 25, 'GAME OVER', 3); text(154, 33, 'EXTENDED PLAY', 4)
text(154, 41, 'GEAR', 5); text(182, 41, 'LOW', 6); text(204, 41, 'HIGH', 7)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../rtl/panel.hex')
open(out, 'w').write('\n'.join(' '.join('%02X' % v for v in r) for r in m) + '\n')
