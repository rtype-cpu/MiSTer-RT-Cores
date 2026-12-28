"""mkdips.py: input scripts that go through every value of every switch with a game running (values of MAME's list)."""
B = dict(lives=[0, 0x80, 1, 0x81], bonus=[0, 0x40, 2, 0x42], coinb=[0, 4, 0x20, 0x24], coina=[0, 8, 0x10, 0x18]); D = [0, 8, 0x20, 0x28]
def script(name, a, b, two=False, more=()):
    o = [(0, 'dswa', a), (0, 'dswb', b)]; f = 40
    for v in (0xF7, 0xF7, 0xEF, 0xEF): o += [(f, 'in3', v), (f + 6, 'in3', 0xFF)]; f += 24          # two coins in each slot
    o += [(150, 'in3', 0xFD if two else 0xFE), (160, 'in3', 0xFF)]
    d = [0xEF, 0xBF, 0x7F, 0xDF, 0xAF, 0x5F]
    for i in range(30): o += [(560 + 28 * i, 'in2', d[i % 6] & (0xFE if i % 3 else 0xFD)), (568 + 28 * i, 'in2', d[i % 6])]
    open(f'scripts/{name}.txt', 'w').write(''.join(f'{f} {k} 0x{v:02X}\n' for f, k, v in sorted(o + list(more), key=lambda t: t[0])))
for i in range(4):          # each run has other combinations, so a mix-up of two switches shows
    script(f'dip{i}', 0xD3 | D[i], B['lives'][i] | B['bonus'][(i + 1) % 4] | B['coinb'][(i + 2) % 4] | B['coina'][(3 * i + 3) % 4], two=i % 2)
script('dip4', 0xDB | 4, 0xC0)                       # endless lives
script('dip5', 0xDB & ~0x10 & 0x3C | 0, 0xC0)        # SWA 1 on and the four unused switches the other way
