#!/usr/bin/env python3
# mkrom.py <zip> <set> <out>: the ROM image as the .mra makes it
import sys,zipfile
z=zipfile.ZipFile(sys.argv[1]); s=sys.argv[2]
S={'quantum':[('136016-201.2e','136016-206.3e'),('136016-102.2f','136016-107.3f'),('136016-203.2hj','136016-208.3hj'),('136016-104.2k','136016-109.3k'),('136016-105.2l','136016-110.3l')],
'quantum1':[('quantum1/136016-101.2e','quantum1/136016-106.3e'),('136016-102.2f','136016-107.3f'),('quantum1/136016-103.2hj','quantum1/136016-108.3hj'),('136016-104.2k','136016-109.3k'),('136016-105.2l','136016-110.3l')],
'quantump':[('quantump/quantump.2%s'%x,'quantump/quantump.3%s'%x) for x in('e','f','hj','k','l')]}[s]
o=bytearray()
for h,l in S:
    for a,b in zip(z.read(h),z.read(l)): o+=bytes((a,b))
o+=z.read('136002-125.6h'); open(sys.argv[3],'wb').write(o)
