"""mame_cfg.py <set> <b4> <b3> <folder>: writes <folder>/<set>.cfg with the DIP switches (1 = on, bit 0 = switch 1).
MAME has switch 1 of B3 on no input the program reads (see README): mame_log.lua CFGDIPS=1 answers that one, 4007."""
import sys
s, b4, b3, d = sys.argv[1], int(sys.argv[2], 0), int(sys.argv[3], 0), sys.argv[4]
v = b4 | (b3 >> 4 & 1) << 9 | (b3 >> 3 & 1) << 10 | (b3 >> 2 & 1) << 11 | (b3 >> 1 & 1) << 12
F = [(0x3, 2), (0xc, 0), (0x10, 0), (0x60, 0), (0x880, 0), (0x1100, 0x100), (0x600, 0x200)]
open(f'{d}/{s}.cfg', 'w').write('<?xml version="1.0"?>\n<mameconfig version="10">\n<system name="%s">\n<input>\n%s</input>\n</system>\n</mameconfig>\n' % (s,
    ''.join(f'<port tag=":DSW" type="DIPSWITCH" mask="{m}" defvalue="{q}" value="{v & m}" />\n' for m, q in F)))
print('DSW %04X' % v)
