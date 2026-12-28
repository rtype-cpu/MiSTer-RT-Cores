#!/usr/bin/env python3
"""builds the ROM image the way MiSTer does and compares it with rom/rom.bin"""
import zipfile,os,zlib,xml.etree.ElementTree as T
b=os.path.dirname(os.path.abspath(__file__))+'/../'; r=T.parse(b+'core/releases/Ten Spot.mra').getroot().find('rom')
z=zipfile.ZipFile(os.path.expanduser('~/roms/tenspot.zip')) if os.path.exists(os.path.expanduser('~/roms/tenspot.zip')) else None
o=b''
for p in r:
    if p.get('repeat'): o+=bytes.fromhex(p.text)*int(p.get('repeat'),0)
    else:
        d=z.read(p.get('name')); assert '%08x'%zlib.crc32(d)==p.get('crc'),p.get('name'); o+=d
print(len(o),o==open(b+'rom/rom.bin','rb').read())
