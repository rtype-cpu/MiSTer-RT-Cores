#!/usr/bin/env python3
"""ay_rom.py <rom image in> <image out> <zip in> <zip out> <sound ROM names...>: replaces the sound
program by one that plays every volume, the envelope shapes and noise on the AY-3-8910s, for MAME and
for the simulation. The list of what plays when goes to <image out>.txt."""
import sys, zipfile
src, dst, zi, zo = sys.argv[1:5]; names = sys.argv[5:]
T = []; what = []; now = 0.0; U = 0.05
def reg(r, v, chip=0): T.extend((r | chip * 0x80, v))
def wait(n, name): global now; T.extend((0xFE, n)); what.append((now, now + n * U, name)); now += n * U
def off(chip=0):
    for r in (8, 9, 10): reg(r, 0, chip)
off(0); off(1); wait(20, 'silence')
for chip in (0, 1):
    reg(0, 117, chip); reg(1, 0, chip); reg(7, 0x3F, chip)
    for v in range(16): reg(8, v, chip); wait(4, f'level chip{chip + 1} {v}')
    reg(7, 0x3E, chip)
    for v in range(16): reg(8, v, chip); wait(4, f'tone chip{chip + 1} {v}')
    off(chip); wait(10, 'silence')
reg(7, 0x3F); reg(11, 7324 & 255); reg(12, 7324 >> 8); reg(8, 16)        # 256 x 7324 clocks: 1.000 s for 16 steps
for s in (0x00, 0x04, 0x08, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E): reg(13, s); wait(42, f'envelope {s:X}')
off(); wait(10, 'silence')
reg(7, 0x37)
for p in (1, 8, 31): reg(6, p); reg(8, 15); wait(20, f'noise {p}')
off(); wait(20, 'silence'); T.append(0xFF)
m = bytearray(b'\xff' * 0x2000)
def at(a, *b): m[a:a + len(b)] = bytes(b)
at(0, 0xF3, 0x31, 0xFE, 0xE7, 0xC3, 0x00, 0x01)            # DI  LD SP,E7FE  JP 0100
at(0x66, 0x32, 0x00, 0xC0, 0xED, 0x45)                      # LD (C000),A  RETN
at(0x100, 0x21, 0x00, 0x02,                                 # LD HL,0200
   0x7E, 0x23,                                              # 103 loop: LD A,(HL)  INC HL
   0xFE, 0xFF, 0x28, 0xFE,                                  # CP FF  JR Z,itself
   0xFE, 0xFE, 0x28, 0x15,                                  # CP FE  JR Z,wait
   0x4E, 0x23,                                              # LD C,(HL)  INC HL
   0xCB, 0x7F, 0x20, 0x08,                                  # BIT 7,A  JR NZ,second (11B)
   0x32, 0x00, 0x50, 0x79, 0x32, 0x00, 0x40, 0x18)          # LD (5000),A  LD A,C  LD (4000),A  JR loop
a = 0x103 + 24; m[a] = (0x103 - (a + 1)) & 255; a += 1
second = a; at(a, 0xCB, 0xBF); a += 2                      # RES 7,A: the chip takes no other register numbers
at(a, 0x32, 0x00, 0x70, 0x79, 0x32, 0x00, 0x60, 0x18); a += 8; m[a] = (0x103 - (a + 1)) & 255; a += 1
waitp = a; at(a, 0x46, 0x23)                                # LD B,(HL)  INC HL
outer = a + 2; at(outer, 0x11, 3605 & 255, 3605 >> 8)       # LD DE,3605 (26 clocks a turn: 0.05 s)
inner = outer + 3; at(inner, 0x1B, 0x7A, 0xB3, 0x20, (inner - (inner + 5)) & 255)      # DEC DE  LD A,D  OR E  JR NZ
e = inner + 5; at(e, 0x10, (outer - (e + 2)) & 255, 0x18, (0x103 - (e + 4)) & 255)      # DJNZ outer  JR loop
m[0x10C] = waitp - 0x10D; m[0x112] = second - 0x113
assert m[0x10B] == 0x28 and m[0x111] == 0x20 and 0x200 + len(T) < 0x2000
m[0x200:0x200 + len(T)] = bytes(T)
r = bytearray(open(src, 'rb').read()); r[0x4000:0x6000] = m; open(dst, 'wb').write(r)
with zipfile.ZipFile(zi) as i, zipfile.ZipFile(zo, 'w') as o:
    for n in i.namelist():
        d = i.read(n)
        if n.split('/')[-1] in names: assert len(d) == 0x2000, len(d); d = bytes(m); print('replaced', n)
        o.writestr(n, d)
open(dst + '.txt', 'w').write(''.join('%.2f %.2f %s\n' % x for x in what)); print('%.1f s' % now)
