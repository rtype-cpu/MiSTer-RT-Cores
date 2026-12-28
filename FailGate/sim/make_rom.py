#!/usr/bin/env python3
"""make_rom.py failgate.zip out.bin : the ROM image as the .mra file makes it."""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); d = b''.join(z.read(n) for n in
 'back1.fail.1c back1.fail.1b back0.fail.1b back0.fail.1c obj.fail.1a fail.k19 fail.k20 fail.f7 fail.f6 fail.f11 fail.d16 back1.fail.2b back0.fail.2b obj.fail.2a'.split())
assert len(d) == 0x114400; open(sys.argv[2], 'wb').write(d)
