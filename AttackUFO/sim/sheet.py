"""Contact sheet of MAME pictures: sheet.py pix.raw out.png first last step [columns]"""
import sys, zlib, struct
src, out, a, e, st = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:6]); cols = int(sys.argv[6]) if len(sys.argv) > 6 else 8
W, H = 176, 184; fr = list(range(a, e, st)); rows = -(-len(fr) // cols); buf = bytearray(cols * (W + 4) * rows * (H + 4) * 3); L = cols * (W + 4) * 3
with open(src, 'rb') as f:
    for k, n in enumerate(fr):
        f.seek(n * 184 * 176 * 4); d = f.read(184 * 176 * 4)
        if len(d) < 184 * 176 * 4: break
        ox, oy = (k % cols) * (W + 4), (k // cols) * (H + 4)
        for y in range(H):
            p = (oy + y) * L + ox * 3; c = 183 - y
            for x in range(W): q = (x * 184 + c) * 4; buf[p + x*3:p + x*3 + 3] = bytes((d[q+2], d[q+1], d[q]))
h = rows * (H + 4); raw = b''.join(b'\0' + bytes(buf[i*L:(i+1)*L]) for i in range(h))
ch = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
open(out, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', L // 3, h, 8, 2, 0, 0, 0)) + ch(b'IDAT', zlib.compress(raw)) + ch(b'IEND', b''))
