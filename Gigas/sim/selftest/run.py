#!/usr/bin/env python3
"""Runs three small Z80 programs on the simulated board and checks memory map,
interrupt rates and one tone. Needs z80asm and sim/obj/tb (build.sh)."""
import array, os, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); obj = os.path.join(here, '..', 'obj', 'self'); os.makedirs(obj, exist_ok=True)
bad = 0
def check(what, got, want):
    global bad
    ok = got in want if isinstance(want, range) else got == want
    if not ok: bad += 1; print(f'FAIL {what}: {got} instead of {want}')
def run(name, mod, frames, *keys):
    b = os.path.join(obj, name); subprocess.run(['z80asm', '-o', b + '.bin', os.path.join(here, name + '.s')], check=True)
    rom = bytearray(0x42600); code = open(b + '.bin', 'rb').read(); rom[:len(code)] = code
    rom[0x38000:0x40000] = bytes((i * 3 + (i >> 8)) & 255 for i in range(0x8000)); open(b + '.rom', 'wb').write(rom)
    out = subprocess.run([os.path.join(here, '..', 'obj', 'tb'), 'run', b + '.rom', hex(mod), str(frames), b, 'every=1000', *keys], check=True, capture_output=True, text=True).stdout
    print(name, out.strip()); return open(b + '_ram.bin', 'rb').read(), b
r, b = run('gigas', 0x10, 60, 'in0=0x7e', 'in1=0xbd', 'dsw1=0x12', 'dsw2=0x34', 'dsw3=0x56', 'dial=0x9c')
check('finished', r[0x1f], 0xaa)
for i, (n, w) in enumerate([('in0', 0x7e), ('in1', 0xbd), ('dsw1', 0x12), ('dsw2', 0x34), ('dial 1', 0x9c), ('dial 2', 0x9c), ('dsw3', 0x56), ('character RAM', 0xa5), ('RAM behind sprites', 0x5a),
                            ('oigas 1', 0x3a), ('oigas 2', 0x9f), ('oigas 3', 0x1a), ('oigas 4', 0xfc)]): check(n, r[0x10 + i], w)
check('NMI per picture', r[0] | r[1] << 8, range(57, 61)); check('interrupts', r[2] | r[3] << 8, range(119, 125))
s = array.array('h', open(b + '.s16', 'rb').read()); s = s[len(s) // 2:]; m = (max(s) + min(s)) / 2
up = sum(1 for x, y in zip(s, s[1:]) if x <= m < y); check('tone in Hz', round(up / (len(s) / 48000)), range(934, 941)); check('level', max(s), 4095)
r, b = run('freekick', 2, 5, 'in0=0x7e', 'in1=0xbd', 'dsw1=0x12', 'dsw2=0x34', 'dsw3=0x56', 'dial=0x9c')
for i, (n, w) in enumerate([('port FF', 0xa5), ('sound data', (0x1234 * 3 + 0x12) & 255), ('dsw1', 0x12), ('dsw2', 0x34), ('dsw3', 0x56), ('in0', 0x7e), ('in1', 0xbd), ('F802', 0), ('dial', 0x9c), ('sprite RAM', 0x5a), ('port A', 0x34)]): check(n, r[0x10 + i], w)
r, b = run('refresh', 0, 10)
check('R after single instructions (as in MAME)', r[0x10:0x1c].hex(), '02030304040404040405' + '0c81'); check('R after interrupt and NMI is odd', (r[1], r[2] & 1, r[3] & 1), (0xaa, 1, 1))
print('selftest', 'failed' if bad else 'passed'); sys.exit(bad != 0)
