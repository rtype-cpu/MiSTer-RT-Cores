"""mknv.py: battery RAM files and input scripts for the tests of scores, credits and reset."""
import glob
base = bytearray(open(glob.glob('look_mame/play/nv/*/nvram')[0], 'rb').read()); assert len(base) == 2048
base[0x13C], base[0x17B], base[0x182] = 0xA5, 0x55, 0xAA; base[0x133] = 0; base[0x332] |= 1; base[0x179] = base[0x17A] = 0
def table(first):       # ten entries from low to high: score (BCD, low byte first), three letters
    o = b''
    for i in range(10):
        v = first * (i + 1); s = f'{v:06d}'; o += bytes([int(s[4:6], 16), int(s[2:4], 16), int(s[0:2], 16)]) + bytes([0x41 + i, 0x42 + i, 0x43 + i])
    return o
def out(n, tab, **k):
    b = bytearray(base); b[0x13D:0x179] = tab
    for a, v in k.items(): b[int(a[1:], 16)] = v
    open(f'nv/{n}.nv', 'wb').write(b)
D = '0 dswa 0xDB\n0 dswb 0xC0\n'; coin = lambda f, v=0xF7: f'{f} in3 0x{v:02X}\n{f + 6} in3 0xFF\n'
def scr(n, t): open(f'scripts/{n}.txt', 'w').write(t)
out('keep', table(1230)); scr('nv_keep', D)                                      # the table must stay
out('swa1', table(1230), x332=base[0x332] & 0xFE); scr('nv_swa1', D)             # switch A-1 was on: factory table
out('clr', table(1230), x133=4); scr('nv_clr', D)                                # "clear credits" was on
out('max', table(1230), x179=0x88); scr('nv_max', D + ''.join(coin(40 + 26 * i, 0xEF if i % 2 else 0xF7) for i in range(5)))
out('rst', table(1230), x179=0x05); scr('nv_rst', D + coin(40) + '90 reset 1\n92 reset 0\n')
out('low', table(10)); scr('nv_low', '0 dswa 0xDB\n0 dswb 0x40\n' + coin(40) + '80 in3 0xFE\n90 in3 0xFF\n' + ''.join(f'{f} in2 0xFE\n{f + 4} in2 0xFF\n' for f in range(500, 1300, 16)) + ''.join(f'{f} in2 0x{v:02X}\n{f + 6} in2 0xFF\n' for f, v in zip(range(1500, 2300, 40), [0x7F, 0xFE] * 10)))
