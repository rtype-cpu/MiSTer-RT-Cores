#!/usr/bin/env python3
"""ROM images for the simulations, made from an .mra and the ROM zips.
usage: make_rom.py <file.mra> <folder with zips> <outdir>
Writes prg/fg/bg/rot/spr/snd.bin and all.bin (the index 0 download)."""
import sys, os, zipfile, zlib
import xml.etree.ElementTree as ET

mra, zips, out = sys.argv[1:4]
os.makedirs(out, exist_ok=True)
root = ET.parse(mra).getroot()
bad = 0

def collect(spec):
    d = {}
    for z in spec.split("|"):
        p = os.path.join(zips, z)
        if os.path.exists(p):
            zf = zipfile.ZipFile(p)
            for i in zf.infolist():
                d.setdefault(i.CRC, (zf, i))
    return d

def part(e, files):
    global bad
    want = int(e.get("crc"), 16)
    if want not in files:
        print("MISSING", e.get("name"), e.get("crc")); bad += 1
        return b""
    zf, i = files[want]
    b = zf.read(i)
    if zlib.crc32(b) != want:
        print("BAD", e.get("name")); bad += 1
    return b

def build(rom):
    files = collect(rom.get("zip")); r = bytearray()
    for e in rom:
        if e.tag == "part":
            r += part(e, files)
        elif e.tag == "interleave":
            w = int(e.get("output")) // 8; ps = [(part(x, files), x.get("map")) for x in e]
            step = max(int(c) for _, m in ps for c in m); n = min(len(b) for b, _ in ps) // step
            o = bytearray(n * w)
            for b, m in ps:
                for lane, c in enumerate(reversed(m)):      # right-most digit is the first byte
                    if c != "0":
                        o[lane::w] = b[int(c) - 1:n * step:step]
            r += o
    return bytes(r)

roms = {r.get("index"): r for r in root.findall("rom")}
g = build(roms["0"]); M = 1 << 20
assert bad or len(g) == 10 * M, len(g)
for n, a, l in (("prg", 0, 1), ("fg", 1, 1), ("bg", 2, 2), ("rot", 4, 2), ("spr", 6, 4)):
    open(os.path.join(out, n + ".bin"), "wb").write(g[a * M:(a + l) * M])
open(os.path.join(out, "all.bin"), "wb").write(g)
s = build(roms["2"]); open(os.path.join(out, "snd.bin"), "wb").write(s)
print(root.findtext("setname"), "%d MB graphics and program, %d MB samples," % (len(g) >> 20, len(s) >> 20), "settings", roms["1"].find("part").text, "MISSING %d" % bad if bad else "all there")
sys.exit(bool(bad))
